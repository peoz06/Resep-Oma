import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/recipe_model.dart';
import '../models/user_model.dart';
import 'auth_service.dart';
import 'firebase_service.dart';

/// Hasil ringkas untuk operasi tulis data.
class ServiceResult {
  final bool ok;
  final String message;
  final String? code;

  const ServiceResult({required this.ok, this.message = '', this.code});
}

typedef RecipePage = ({
  List<Recipe> recipes,
  DocumentSnapshot<Map<String, dynamic>>? next,
});

typedef FavoritePage = ({
  Map<String, DateTime> dates,
  DocumentSnapshot<Map<String, dynamic>>? next,
});

typedef AdminPage<T> = ({
  List<T> items,
  DocumentSnapshot<Map<String, dynamic>>? next,
});

/// Lapisan data aplikasi berbasis Cloud Firestore.
///
/// Koleksi yang dipakai:
/// - `recipes/{id}`    — resep beserta bahan & langkah
/// - `favorites/{uid__recipeId}` — resep yang disukai pengguna
/// - `likes`, `recooks`, `follows` — aktivitas per akun
/// - `recipes/{id}/comments` — ulasan dan rating
/// - `notifications` — aktivitas resep penulis
/// - `drafts/{uid}` — satu draf teks per akun
/// - `reports/{id}`    — laporan resep dari komunitas
/// - `users/{uid}`     — profil pengguna (lihat [AuthService])
///
/// Bila Firebase belum dikonfigurasi, semua metode mengembalikan hasil gagal
/// sehingga pemanggil bisa jatuh ke data contoh (mode offline).
class RecipeService {
  static bool get isReady => FirebaseService.isReady;

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _recipes =>
      _db.collection('recipes');
  static CollectionReference<Map<String, dynamic>> get _favorites =>
      _db.collection('favorites');
  static CollectionReference<Map<String, dynamic>> get _likes =>
      _db.collection('likes');
  static CollectionReference<Map<String, dynamic>> get _recooks =>
      _db.collection('recooks');
  static CollectionReference<Map<String, dynamic>> get _follows =>
      _db.collection('follows');
  static CollectionReference<Map<String, dynamic>> get _notifications =>
      _db.collection('notifications');
  static CollectionReference<Map<String, dynamic>> get _drafts =>
      _db.collection('drafts');
  static CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('reports');
  static CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  static const Duration _readTimeout = Duration(seconds: 10);
  static const int _pageSize = 25;
  static const int maxRecipeRows = 12;
  static const int maxReportReason = 500;

  /// Epoch milidetik `createdAt` dokumen; 0 bila tidak ada.
  static int _createdAtOf(DocumentSnapshot<Map<String, dynamic>> doc) {
    final value = doc.data()?['createdAt'];
    if (value is Timestamp) return value.millisecondsSinceEpoch;
    if (value is DateTime) return value.millisecondsSinceEpoch;
    return 0;
  }

  static ServiceResult get _notConfigured =>
      ServiceResult(ok: false, message: FirebaseService.humanError);

  /// Baca query dengan waktu tunggu; bila server tak terjangkau (offline),
  /// jatuh ke cache lokal Firestore agar data tetap tampil.
  static Future<QuerySnapshot<Map<String, dynamic>>> _read(
    Query<Map<String, dynamic>> query,
  ) async {
    try {
      return await query.get().timeout(_readTimeout);
    } on TimeoutException {
      return await query.get(const GetOptions(source: Source.cache));
    }
  }

  /// Baca query terbaru dari server agar perubahan lintas perangkat langsung
  /// terlihat; jatuh ke cache lokal bila offline atau timeout.
  static Future<QuerySnapshot<Map<String, dynamic>>> _readFresh(
    Query<Map<String, dynamic>> query,
  ) async {
    try {
      return await query
          .get(const GetOptions(source: Source.server))
          .timeout(_readTimeout);
    } on TimeoutException {
      return await query.get(const GetOptions(source: Source.cache));
    } on FirebaseException catch (e) {
      if (e.code != 'unavailable') rethrow;
      return await query.get(const GetOptions(source: Source.cache));
    }
  }

  /// Baca satu dokumen dengan waktu tunggu; jatuh ke cache bila offline.
  static Future<DocumentSnapshot<Map<String, dynamic>>> _readDoc(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get().timeout(const Duration(seconds: 6));
    } on TimeoutException {
      return await ref.get(const GetOptions(source: Source.cache));
    }
  }

  static Future<AdminPage<T>> _fetchAdminPage<T>(
    Query<Map<String, dynamic>> collection,
    T Function(DocumentSnapshot<Map<String, dynamic>>) decode,
    DocumentSnapshot<Map<String, dynamic>>? after,
  ) async {
    // Urutkan terbaru dulu agar laporan/akun mendesak ada di halaman pertama.
    // shortcut: dokumen lama tanpa createdAt baru muncul setelah di-backfill.
    var query =
        collection.orderBy('createdAt', descending: true).limit(_pageSize);
    if (after != null) query = query.startAfterDocument(after);
    final snapshot = await query
        .get(const GetOptions(source: Source.server)).timeout(_readTimeout);
    final docs = snapshot.docs;
    return (
      items: docs.map(decode).toList(),
      next: docs.length == _pageSize ? docs.last : null,
    );
  }

  static Future<int?> _countDocuments(Query<Map<String, dynamic>> query) async {
    try {
      return (await query.count().get().timeout(_readTimeout)).count;
    } on FirebaseException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  static String errorMessage(Object e) {
    if (e is TimeoutException) {
      return 'Koneksi ke Firestore terlalu lama. Coba muat resep lagi.';
    }
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Anda tidak punya izin untuk melakukan aksi ini.';
        case 'unavailable':
          return 'Tidak ada koneksi internet ke Firestore.';
        case 'unauthenticated':
          return 'Sesi Anda telah berakhir. Silakan masuk kembali.';
        case 'failed-precondition':
          return 'Database belum siap untuk aksi ini. Coba lagi nanti atau hubungi admin.';
        default:
          return 'Gagal mengakses database. Silakan coba lagi.';
      }
    }
    return 'Gagal mengakses database.';
  }

  // ───────────────────────── RESEP ─────────────────────────

  /// Ambil satu halaman katalog, mulai dari resep terbaru.
  static Future<RecipePage> fetchRecipes({
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async {
    if (!isReady) return (recipes: const <Recipe>[], next: null);
    var query = _recipes.orderBy('createdAt', descending: true).limit(_pageSize);
    if (after != null) query = query.startAfterDocument(after);

    // Cache kosong saat koneksi lambat bukan bukti katalog di server kosong.
    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await query.get(const GetOptions(source: Source.server))
          .timeout(_readTimeout);
    } on TimeoutException {
      snap = await query.get(const GetOptions(source: Source.cache));
      if (snap.docs.isEmpty) rethrow;
    } on FirebaseException catch (e) {
      if (e.code != 'unavailable') rethrow;
      snap = await query.get(const GetOptions(source: Source.cache));
      if (snap.docs.isEmpty) rethrow;
    }
    final docs = snap.docs;
    return (
      recipes: docs.map(_decodeRecipe).whereType<Recipe>().toList(),
      // Pakai dokumen mentah terakhir agar dokumen rusak tidak memutus kursor.
      next: docs.isNotEmpty && (docs.length == _pageSize || snap.metadata.isFromCache)
          ? docs.last
          : null,
    );
  }

  static Recipe? _decodeRecipe(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) return null;
    try {
      return Recipe.fromFirestore(doc.id, data);
    } on TypeError {
      return null;
    }
  }

  static Future<Recipe?> fetchRecipe(String id) async {
    if (!isReady) return null;
    final doc = await _recipes.doc(id)
        .get(const GetOptions(source: Source.server)).timeout(_readTimeout);
    return _decodeRecipe(doc);
  }

  /// Ambil satu halaman resep milik [uid], dibatasi per [_pageSize].
  static Future<RecipePage> fetchOwnRecipesPage(
    String uid, {
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async {
    if (!isReady) return (recipes: const <Recipe>[], next: null);
    var query = _recipes
        .where('authorId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .limit(_pageSize);
    if (after != null) query = query.startAfterDocument(after);
    final snap = await _readFresh(query);
    final docs = snap.docs;
    return (
      recipes: docs.map(_decodeRecipe).whereType<Recipe>().toList(),
      next: docs.length == _pageSize ? docs.last : null,
    );
  }

  static Future<int?> countOwnRecipes(String uid) async =>
      isReady ? _countDocuments(_recipes.where('authorId', isEqualTo: uid)) : null;

  static Future<List<Recipe>> fetchRecipesById(Iterable<String> ids) async {
    if (!isReady) return const [];
    final remaining = ids.toList();
    final recipes = <Recipe>[];
    for (var start = 0; start < remaining.length; start += 30) {
      final snap = await _read(_recipes.where(
        FieldPath.documentId, whereIn: remaining.skip(start).take(30).toList(),
      ));
      recipes.addAll(snap.docs.map(_decodeRecipe).whereType<Recipe>());
    }
    return recipes;
  }

  static Future<ServiceResult> saveRecipe({
    String? recipeId,
    required String authorId,
    required String title,
    required String description,
    required String category,
    required String cookTime,
    required String servings,
    required String difficulty,
    required String image,
    List<String> images = const [],
    required List<Map<String, String>> ingredients,
    required List<Map<String, String>> steps,
  }) async {
    if (!isReady) return _notConfigured;
    if (!AuthService.hasRealSession ||
        AuthService.firebaseUser?.uid != authorId) {
      return const ServiceResult(
          ok: false,
          message: 'Masuk dengan akun pemilik resep terlebih dahulu.');
    }
    try {
      final data = <String, dynamic>{
        'title': title,
        'description': description,
        'category': category,
        'filterKey': category.toLowerCase(),
        'cookTime': cookTime,
        'servings': servings,
        'difficulty': difficulty,
        'image': image,
        'images': images,
        'ingredients': ingredients,
        'steps': steps,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (recipeId != null) {
        return await _db.runTransaction<ServiceResult>((transaction) async {
          final ref = _recipes.doc(recipeId);
          final snapshot = await transaction.get(ref);
          if (!snapshot.exists) {
            return const ServiceResult(
                ok: false, message: 'Resep sudah tidak tersedia.');
          }
          if (snapshot.data()?['authorId'] != authorId) {
            final actor = await transaction.get(_users.doc(authorId));
            final data = actor.data();
            if (data == null ||
                data['role'] != 'admin' ||
                (data['status'] ?? 'active') != 'active') {
              return const ServiceResult(
                  ok: false,
                  message: 'Anda hanya bisa mengedit resep sendiri.');
            }
          }
          transaction.update(ref, {
            ...data,
            'verified': false,
          });
          return const ServiceResult(
              ok: true, message: 'Perubahan resep berhasil disimpan.');
        });
      }

      final now = DateTime.now();
      final code = '#RSP-${1000 + now.millisecondsSinceEpoch % 9000}';
      final profile = await _readDoc(_users.doc(authorId));
      if (profile.data() == null) {
        return const ServiceResult(ok: false, message: 'Profil penulis tidak ditemukan.');
      }
      await _recipes.add({
        ...data,
        'code': code,
        'authorId': authorId,
        'authorName': profile.data()!['name'],
        'authorAvatar': profile.data()!['avatar'],
        'likesCount': 0,
        'recooksCount': 0,
        'verified': false,
        'status': 'published',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return ServiceResult(
        ok: true,
        code: code,
        message: 'Resep "$title" berhasil dipublikasikan!',
      );
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<ServiceResult> deleteRecipe(String id) async {
    if (!isReady) return _notConfigured;
    try {
      await _recipes.doc(id).delete();
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }

    // Favorit milik pengguna lain dan laporan moderasi tetap disimpan, bukan dihapus oleh client.
    return const ServiceResult(ok: true, message: 'Resep telah dihapus.');
  }

  static Future<ServiceResult> setRecipeVerified(String id, bool verified) async {
    if (!isReady) return _notConfigured;
    try {
      await _recipes.doc(id).update({'verified': verified});
      return ServiceResult(ok: true,
          message: verified ? 'Resep terverifikasi.' : 'Verifikasi resep dicabut.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<Map<String, dynamic>?> fetchDraft(String uid) async {
    if (!isReady) return null;
    return (await _readDoc(_drafts.doc(uid))).data();
  }

  static Object? draftVersion(Map<String, dynamic> data) =>
      data['revision'] ?? data['updatedAt'];

  /// [expectedVersion] adalah versi draf yang dipegang perangkat ini.
  /// Bila server sudah punya versi lain, simpan ditolak (`conflict: true`)
  /// sampai pemanggil memaksa dengan [force].
  static Future<({ServiceResult result, String? revision, bool conflict})> saveDraft(
    String uid, Map<String, dynamic> data, {
    Object? expectedVersion,
    bool force = false,
  }) async {
    // shortcut: satu draf teks per akun; buat daftar draf jika pengguna perlu beberapa.
    if (!isReady) return (result: _notConfigured, revision: null, conflict: false);
    final title = data['title'];
    if (uid != AuthService.firebaseUser?.uid || !AuthService.hasRealSession ||
        title is! String || title.trim().isEmpty || title.trim().length > 60) {
      return (
        result: const ServiceResult(ok: false, message: 'Masukkan judul draf (maksimal 60 karakter).'),
        revision: null,
        conflict: false,
      );
    }
    try {
      // Baca dulu agar draf perangkat lain tidak tertimpa tanpa konfirmasi.
      final current = (await _readDoc(_drafts.doc(uid))).data();
      if (!force && current != null && draftVersion(current) != expectedVersion) {
        return (
          result: const ServiceResult(
              ok: false, message: 'Draf versi lebih baru ada di perangkat lain.'),
          revision: null,
          conflict: true,
        );
      }
      final revision = _drafts.doc().id;
      await _drafts.doc(uid).set({
        ...data, 'uid': uid, 'revision': revision, 'updatedAt': FieldValue.serverTimestamp(),
      });
      return (
        result: const ServiceResult(ok: true, message: 'Draf tersimpan. Foto lokal tidak ikut tersimpan.'),
        revision: revision,
        conflict: false,
      );
    } catch (e) {
      return (result: ServiceResult(ok: false, message: errorMessage(e)),
          revision: null, conflict: false);
    }
  }

  static Future<ServiceResult> deleteDraft(String uid, {Object? expectedVersion}) async {
    if (!isReady) return _notConfigured;
    if (uid != AuthService.firebaseUser?.uid) {
      return const ServiceResult(ok: false, message: 'Masuk dengan akun pemilik draf.');
    }
    try {
      final ref = _drafts.doc(uid);
      if (expectedVersion == null) {
        await ref.delete();
      } else {
        final removed = await _db.runTransaction((tx) async {
          final current = (await tx.get(ref)).data();
          if (current == null) return true;
          if (draftVersion(current) != expectedVersion) return false;
          tx.delete(ref);
          return true;
        });
        if (!removed) {
          return const ServiceResult(ok: false, message: 'Versi draf yang lebih baru dipertahankan.');
        }
      }
      return const ServiceResult(ok: true, message: 'Draf dihapus.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  // ───────────────────────── FAVORIT ─────────────────────────

  static String _docId(String uid, String recipeId) => '${uid}__$recipeId';

  /// Ambil satu halaman metadata favorit milik [uid] dari server.
  static Future<FavoritePage> fetchFavoriteDatesPage(
    String uid, {
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async {
    if (!isReady) return (dates: const <String, DateTime>{}, next: null);
    var query = _favorites
        .where('uid', isEqualTo: uid)
        .orderBy(FieldPath.documentId)
        .limit(_pageSize);
    if (after != null) query = query.startAfterDocument(after);
    final snap = await _readFresh(query);
    final docs = snap.docs;
    return (
      dates: {
        for (final doc in docs)
          if (doc.data() case {'recipeId': String id})
            id: DateTime.fromMillisecondsSinceEpoch(_createdAtOf(doc)),
      },
      next: docs.length == _pageSize ? docs.last : null,
    );
  }

  /// Ambil dokumen favorit/suka milik [uid] untuk daftar [ids], per 30 id
  /// (batas `whereIn`). Filter lewat field `recipeId`, bukan `__name__`:
  /// `__name__ IN` ikut mengevaluasi dokumen yang tidak ada, dan rule
  /// `resource.data.uid` gagal di sana sehingga query ditolak permission-denied.
  static Future<List<DocumentSnapshot<Map<String, dynamic>>>> _docsByRecipeIds(
    CollectionReference<Map<String, dynamic>> collection,
    String uid,
    List<String> ids,
  ) async {
    final docs = <DocumentSnapshot<Map<String, dynamic>>>[];
    for (var start = 0; start < ids.length; start += 30) {
      final snap = await _readFresh(collection
          .where('uid', isEqualTo: uid)
          .where('recipeId', whereIn: ids.skip(start).take(30).toList()));
      docs.addAll(snap.docs);
    }
    return docs;
  }

  /// Baca status favorit untuk daftar [recipeIds] tertentu (hemat kuota baca),
  /// atau halaman pertama jika [recipeIds] tidak diberikan.
  static Future<Map<String, DateTime>> fetchFavoriteDates(
    String uid, {
    Iterable<String>? recipeIds,
  }) async {
    if (!isReady) return const {};
    if (recipeIds == null) {
      return (await fetchFavoriteDatesPage(uid)).dates;
    }
    final ids = recipeIds.toSet().toList();
    if (ids.isEmpty) return const {};
    final docs = await _docsByRecipeIds(_favorites, uid, ids);
    return {
      for (final doc in docs)
        if (doc.data() case {'recipeId': String id})
          id: DateTime.fromMillisecondsSinceEpoch(_createdAtOf(doc)),
    };
  }

  /// Tambah/hapus favorit. Mengembalikan status favorit TERBARU, atau null
  /// bila operasi gagal.
  static Future<bool?> toggleFavorite({
    required String uid,
    required String recipeId,
  }) async {
    if (!isReady) return null;
    try {
      return await _db.runTransaction<bool>((tx) async {
        final ref = _favorites.doc(_docId(uid, recipeId));
        if ((await tx.get(ref)).exists) {
          tx.delete(ref);
          return false;
        }
        tx.set(ref, {
          'uid': uid,
          'recipeId': recipeId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
    } catch (_) {
      return null;
    }
  }

  /// Baca status suka untuk daftar [recipeIds] tertentu (hemat kuota baca),
  /// atau halaman pertama jika [recipeIds] tidak diberikan.
  static Future<Set<String>> fetchLikedIds(
    String uid, {
    Iterable<String>? recipeIds,
  }) async {
    if (!isReady) return const {};
    if (recipeIds == null) {
      final snap = await _readFresh(
        _likes
            .where('uid', isEqualTo: uid)
            .orderBy(FieldPath.documentId)
            .limit(_pageSize),
      );
      return snap.docs
          .map((d) => d.data()['recipeId'])
          .whereType<String>()
          .toSet();
    }
    final ids = recipeIds.toSet().toList();
    if (ids.isEmpty) return const {};
    final docs = await _docsByRecipeIds(_likes, uid, ids);
    return {
      for (final doc in docs)
        if (doc.data()?['recipeId'] case String id) id,
    };
  }

  /// Like dan angka pada resep selalu diubah dalam satu transaksi.
  static Future<bool?> toggleLike(String uid, String recipeId) async {
    if (!isReady || uid != AuthService.firebaseUser?.uid ||
        !AuthService.hasRealSession) {
      return null;
    }
    try {
      return await _db.runTransaction<bool>((tx) async {
        final recipeRef = _recipes.doc(recipeId);
        final likeRef = _likes.doc(_docId(uid, recipeId));
        final recipe = await tx.get(recipeRef);
        final like = await tx.get(likeRef);
        final notificationRef = _notifications.doc('like-${_docId(uid, recipeId)}');
        final notification = await tx.get(notificationRef);
        if (!recipe.exists) throw StateError('Resep tidak ditemukan');
        final recipeData = recipe.data();
        final liked = !like.exists;
        final count = (recipeData?['likesCount'] as num?)?.toInt() ?? 0;
        tx.update(recipeRef, {'likesCount': count + (liked ? 1 : -1)});
        if (liked) {
          tx.set(likeRef, {
            'uid': uid, 'recipeId': recipeId,
            'createdAt': FieldValue.serverTimestamp(),
          });
          final author = recipeData?['authorId'] as String?;
          if (author != null && author != uid && !notification.exists) {
            tx.set(notificationRef, {
              'recipientId': author, 'actorId': uid, 'recipeId': recipeId,
              'kind': 'like', 'title': recipeData?['title'],
              'seen': false, 'createdAt': FieldValue.serverTimestamp(),
            });
          }
        } else {
          tx.delete(likeRef);
          // Notifikasi like tidak boleh tertinggal setelah unlike.
          if (notification.exists) tx.delete(notificationRef);
        }
        return liked;
      });
    } catch (_) {
      return null;
    }
  }

  /// Setiap akun dapat menandai satu recook untuk satu resep.
  static Future<ServiceResult> markRecook(String uid, String recipeId) async {
    if (!isReady || uid != AuthService.firebaseUser?.uid ||
        !AuthService.hasRealSession) {
      return const ServiceResult(ok: false, message: 'Masuk akun untuk menandai recook.');
    }
    try {
      return await _db.runTransaction<ServiceResult>((tx) async {
        final recipeRef = _recipes.doc(recipeId);
        final recookRef = _recooks.doc(_docId(uid, recipeId));
        final recipe = await tx.get(recipeRef);
        final existing = await tx.get(recookRef);
        if (!recipe.exists) {
          return const ServiceResult(ok: false, message: 'Resep sudah tidak tersedia.');
        }
        if (existing.exists) {
          return const ServiceResult(ok: false, message: 'Anda sudah menandai recook resep ini.');
        }
        final recipeData = recipe.data();
        final count = (recipeData?['recooksCount'] as num?)?.toInt() ?? 0;
        tx.update(recipeRef, {'recooksCount': count + 1});
        tx.set(recookRef, {
          'uid': uid, 'recipeId': recipeId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        final author = recipeData?['authorId'] as String?;
        if (author != null && author != uid) {
          tx.set(_notifications.doc('recook-${_docId(uid, recipeId)}'), {
            'recipientId': author, 'actorId': uid, 'recipeId': recipeId,
            'kind': 'recook', 'title': recipeData?['title'],
            'seen': false, 'createdAt': FieldValue.serverTimestamp(),
          });
        }
        return const ServiceResult(ok: true, message: 'Recook berhasil dicatat.');
      });
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  /// true bila [uid] sudah menandai recook resep ini.
  static Future<bool> hasRecooked(String uid, String recipeId) async {
    if (!isReady || uid.isEmpty) return false;
    try {
      return (await _readDoc(_recooks.doc(_docId(uid, recipeId)))).exists;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchComments(String recipeId) async {
    if (!isReady) return const [];
    // shortcut: hanya 20 ulasan terbaru; tambahkan pagination jika riwayat lengkap diperlukan.
    final snap = await _read(_recipes.doc(recipeId).collection('comments')
        .orderBy('createdAt', descending: true).limit(20));
    return [for (final doc in snap.docs) {'id': doc.id, ...doc.data()}];
  }

  static Future<ServiceResult> addComment({
    required String uid, required String recipeId,
    required String text, required int rating,
  }) async {
    if (!isReady) return _notConfigured;
    if (uid != AuthService.firebaseUser?.uid || !AuthService.hasRealSession ||
        text.trim().isEmpty || text.trim().length > 500 || rating < 1 || rating > 5) {
      return const ServiceResult(ok: false, message: 'Ulasan tidak valid.');
    }
    try {
      final recipe = await _readDoc(_recipes.doc(recipeId));
      if (!recipe.exists) return const ServiceResult(ok: false, message: 'Resep tidak ditemukan.');
      final profile = await _readDoc(_users.doc(uid));
      if (!profile.exists) return const ServiceResult(ok: false, message: 'Profil tidak ditemukan.');
      // shortcut: satu ulasan per akun per resep agar rating tak bisa dispam.
      final comment = _recipes.doc(recipeId).collection('comments')
          .doc(_docId(uid, recipeId));
      final existing = await _readDoc(comment);
      if (existing.exists) {
        await comment.update({'text': text.trim(), 'rating': rating});
        return const ServiceResult(ok: true, message: 'Ulasan diperbarui.');
      }
      final notificationRef = _notifications.doc('comment-${comment.id}');
      final oldNotification = await _readDoc(notificationRef);
      final batch = _db.batch();
      batch.set(comment, {
        'authorId': uid, 'authorName': profile.data()!['name'], 'text': text.trim(),
        'rating': rating, 'createdAt': FieldValue.serverTimestamp(),
      });
      final author = recipe.data()?['authorId'] as String?;
      if (author != null && author != uid && !oldNotification.exists) {
        batch.set(notificationRef, {
          'recipientId': author, 'actorId': uid, 'recipeId': recipeId,
          'kind': 'comment', 'eventId': comment.id,
          'title': recipe.data()?['title'], 'seen': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
      return const ServiceResult(ok: true, message: 'Ulasan terkirim.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<ServiceResult> deleteComment(String recipeId, String commentId) async {
    if (!isReady) return _notConfigured;
    try {
      await _recipes.doc(recipeId).collection('comments').doc(commentId).delete();
      return const ServiceResult(ok: true, message: 'Ulasan dihapus.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<bool?> toggleFollow(String uid, String authorId) async {
    if (!isReady || uid == authorId || authorId.isEmpty ||
        uid != AuthService.firebaseUser?.uid || !AuthService.hasRealSession) {
      return null;
    }
    try {
      final ref = _follows.doc(_docId(uid, authorId));
      final existing = await _readDoc(ref);
      if (existing.exists) {
        await ref.delete();
        return false;
      }
      await ref.set({
        'followerId': uid, 'followingId': authorId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isFollowing(String uid, String authorId) async {
    if (!isReady || authorId.isEmpty) return false;
    return (await _readDoc(_follows.doc(_docId(uid, authorId)))).exists;
  }

  static Future<(int, int)> followCounts(String uid) async {
    if (!isReady) return (0, 0);
    final counts = await Future.wait([
      _follows.where('followingId', isEqualTo: uid).count().get(),
      _follows.where('followerId', isEqualTo: uid).count().get(),
    ]).timeout(_readTimeout);
    return (counts[0].count ?? 0, counts[1].count ?? 0);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> watchNotifications(
      String uid, {bool unreadOnly = false}) {
    final query = _notifications.where('recipientId', isEqualTo: uid);
    if (unreadOnly) return query.where('seen', isEqualTo: false).limit(1).snapshots();
    // shortcut: hanya 30 notifikasi terbaru; tambahkan pagination jika riwayat lengkap diperlukan.
    return query.orderBy('createdAt', descending: true).limit(30).snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>>? _unreadStream;
  static String? _unreadStreamUid;

  /// Satu listener untuk penanda belum dibaca, dibagi ke semua header tab.
  /// Broadcast: beberapa header berlangganan tanpa beberapa query Firestore.
  /// Langganan ikut berhenti saat header terakhir dilepas.
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchUnreadNotifications(
      String uid) {
    final existing = _unreadStream;
    if (_unreadStreamUid == uid && existing != null) return existing;
    late final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
    stream = watchNotifications(uid, unreadOnly: true).asBroadcastStream(
      onCancel: (subscription) {
        subscription.cancel();
        // Jangan hapus stream pengganti bila uid berganti saat masih berlangganan.
        if (identical(_unreadStream, stream)) {
          _unreadStream = null;
          _unreadStreamUid = null;
        }
      },
    );
    _unreadStreamUid = uid;
    _unreadStream = stream;
    return stream;
  }

  static Future<void> markNotificationRead(String id) =>
      _notifications.doc(id).update({'seen': true});

  // ───────────────────────── LAPORAN ─────────────────────────

  static Map<String, dynamic> _reportToMap(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    String text(String key, [String fallback = '']) =>
        switch (data[key]) { String value => value, _ => fallback };
    return {
      'id': doc.id,
      'recipeId': text('recipeId'),
      'recipeTitle': text('recipeTitle', 'Judul tidak tersedia'),
      'reporterName': text('reporterName', 'Anonim'),
      'reporterId': text('reporterId'),
      'reason': text('reason'),
      'status': text('status', 'open'),
      'createdAt': data['createdAt'],
    };
  }

  static Future<AdminPage<Map<String, dynamic>>> fetchReports({
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async {
    if (!isReady) return (items: const <Map<String, dynamic>>[], next: null);
    return _fetchAdminPage(_reports, _reportToMap, after);
  }

  static Future<int?> countOpenReports() async => isReady
      ? _countDocuments(_reports.where('status', isEqualTo: 'open'))
      : null;

  static Future<ServiceResult> submitReport({
    required String reporterId,
    required String recipeId,
    required String reason,
  }) async {
    if (!isReady) return _notConfigured;
    final trimmed = reason.trim();
    if (trimmed.isEmpty || trimmed.length > maxReportReason) {
      return const ServiceResult(ok: false, message: 'Isi alasan laporan, maksimal 500 karakter.');
    }
    try {
      final [profile, recipe] = await Future.wait([
        _readDoc(_users.doc(reporterId)), _readDoc(_recipes.doc(recipeId)),
      ]);
      final title = recipe.data()?['title'];
      if (title is! String) {
        return const ServiceResult(ok: false, message: 'Resep tidak tersedia untuk dilaporkan.');
      }
      if (!profile.exists) {
        return const ServiceResult(ok: false, message: 'Profil pelapor tidak ditemukan.');
      }
      await _reports.doc(_docId(reporterId, recipeId)).set({
        'recipeId': recipeId,
        'recipeTitle': title,
        'reporterId': reporterId,
        'reporterName': profile.data()!['name'],
        'reason': trimmed,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return const ServiceResult(
        ok: true,
        message: 'Laporan terkirim. Terima kasih sudah menjaga komunitas.',
      );
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return const ServiceResult(ok: false, message:
            'Laporan ditolak. Resep mungkin berubah atau sudah pernah Anda laporkan.');
      }
      return ServiceResult(ok: false, message: errorMessage(e));
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<ServiceResult> resolveReport(String id) async {
    if (!isReady) return _notConfigured;
    try {
      await _reports.doc(id).update({
        'status': 'resolved',
        'resolvedAt': FieldValue.serverTimestamp(),
      });
      return const ServiceResult(
          ok: true, message: 'Laporan ditandai selesai.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  // ───────────────────────── PENGGUNA ─────────────────────────

  static Future<AdminPage<AppUser>> fetchUsers({
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async {
    if (!isReady) return (items: const <AppUser>[], next: null);
    return _fetchAdminPage(_users, (doc) => AppUser.fromFirestore(doc.id, doc.data()!), after);
  }

  static Future<int?> countUsers() async =>
      isReady ? _countDocuments(_users) : null;

  /// Admin membuat "undangan" profil. Akun login-nya baru terbentuk saat
  /// pemilik email tersebut mendaftar lewat aplikasi. Profil pending hanya
  /// catatan admin; client pengguna tidak membaca/menghapus profil orang lain.
  static Future<ServiceResult> createPendingUser({
    required String name,
    required String email,
  }) async {
    if (!isReady) return _notConfigured;
    try {
      final normalized = email.trim().toLowerCase();
      final query = await _users
          .where('email', isEqualTo: normalized)
          .limit(5)
          .get()
          .timeout(const Duration(seconds: 6));
      final already = query.docs.isNotEmpty;
      if (already) {
        return const ServiceResult(
          ok: false,
          message: 'Email tersebut sudah terdaftar.',
        );
      }

      await _users.add({
        'name': name,
        'email': normalized,
        'role': 'user',
        'status': 'baru',
        'avatar': null,
        'provider': 'password',
        'code': AppUser.generateCode(),
        'pending': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ServiceResult(
        ok: true,
        message:
            'Catatan pending "$name" dibuat. Akun login harus didaftarkan secara terpisah.',
      );
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<ServiceResult> setUserStatus(String uid, String status) async {
    if (!isReady) return _notConfigured;
    if (!const ['active', 'suspended', 'banned'].contains(status)) {
      return const ServiceResult(
          ok: false, message: 'Status pengguna tidak valid.');
    }
    if (uid == AuthService.firebaseUser?.uid) {
      return const ServiceResult(
          ok: false, message: 'Anda tidak bisa memoderasi akun sendiri.');
    }
    try {
      final profile = await _readDoc(_users.doc(uid));
      if (profile.data()?['pending'] == true) {
        return const ServiceResult(ok: false,
            message: 'Profil pending belum punya akun login untuk dimoderasi.');
      }
      await _users.doc(uid).update(
        {'status': status, 'updatedAt': FieldValue.serverTimestamp()},
      );
      return const ServiceResult(
          ok: true, message: 'Status pengguna diperbarui.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<ServiceResult> setUserRole(String uid, String role) async {
    if (!isReady) return _notConfigured;
    if (!const ['user', 'creator', 'admin'].contains(role) ||
        uid == AuthService.firebaseUser?.uid) {
      return const ServiceResult(ok: false, message: 'Role tidak valid atau akun sendiri.');
    }
    try {
      final profile = await _readDoc(_users.doc(uid));
      if (profile.data()?['pending'] == true) {
        return const ServiceResult(ok: false,
            message: 'Profil pending belum punya akun login. Ubah role sesudah pemilik mendaftar.');
      }
      await _users.doc(uid).update({'role': role, 'updatedAt': FieldValue.serverTimestamp()});
      return const ServiceResult(ok: true, message: 'Role pengguna diperbarui.');
    } catch (e) {
      return ServiceResult(ok: false, message: errorMessage(e));
    }
  }

  static Future<ServiceResult> banUser(String uid) =>
      setUserStatus(uid, 'banned');
}
