import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;
import 'package:flutter/material.dart';
import '../models/recipe_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firebase_service.dart';
import '../services/recipe_service.dart';
import '../theme/app_theme.dart';
import '../widgets/recipe_detail_sheet.dart';
import 'admin_screens.dart';
import 'auth_screens.dart';
import 'beranda_screen.dart';
import 'eksplor_screen.dart';
import 'favorit_screen.dart';
import 'profil_screen.dart';
import 'unggah_resep_screen.dart';

enum AppMode {
  user,
  auth,
  admin,
}

class MainNavigationScreen extends StatefulWidget {
  final bool darkMode;
  final ValueChanged<bool> onToggleDarkMode;

  const MainNavigationScreen({
    super.key,
    required this.darkMode,
    required this.onToggleDarkMode,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  AppMode _currentMode = AppMode.user;

  // Guest State by default!
  bool _isLoggedIn = false;
  String? _currentUserId;
  String _currentUserRole = 'user';
  String _currentUserName = 'Tamu';
  String _currentUserEmail = 'guest@resepoma.id';
  String? _currentUserAvatar;
  bool _pendingUploadAfterLogin = false;

  bool _loadingRecipes = true;
  Recipe? _editingRecipe;
  bool _uploadHasUnsavedChanges = false;

  // User Mode Index: 0: Beranda, 1: Eksplor, 2: Unggah, 3: Favorit, 4: Profil
  int _userNavIndex = 0;

  /// Tab yang sudah pernah dibuka. Tab lain belum dibangun agar tidak memicu
  /// query tambahan saat aplikasi mulai.
  final Set<int> _visitedTabs = {0};

  // Auth Mode: 'login' or 'register'
  String _authScreen = 'login';

  // Admin Mode Index: 0: Recipes, 1: Users, 2: Settings
  int _adminNavIndex = 0;

  late List<Recipe> _recipes;
  RecipePage? _recipePage;
  bool _loadingMoreRecipes = false;
  int _catalogRequest = 0;
  List<Recipe> _personalRecipes = [];
  DocumentSnapshot<Map<String, dynamic>>? _nextPersonalDoc;
  bool _loadingPersonalRecipes = false;
  bool _loadingMorePersonal = false;
  String? _personalRecipesError;
  int _personalRequest = 0;
  Map<String, DateTime> _favoriteDates = {};
  Set<String> _likedIds = {};
  final _favoriteWrites = <(String, String)>{};
  String? _toastMessage;
  bool _toastIsError = false;
  bool _offlineMode = false;
  String? _recipesError;
  StreamSubscription<AppUser?>? _profileSubscription;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _recipes = [];
    _bootstrap();
  }

  /// Urutan awal aplikasi:
  /// 1. siapkan Firebase (bila sudah dikonfigurasi)
  /// 2. pulihkan sesi tersimpan; tamu tidak perlu sesi Firebase untuk membaca resep
  /// 3. muat daftar resep
  Future<void> _bootstrap() async {
    await FirebaseService.init();

    if (FirebaseService.isReady) {
      final hadSession = AuthService.hasRealSession;
      final restored = await AuthService.restoreSession();
      if (!mounted) return;
      if (restored.ok && restored.user != null) {
        _applyUser(restored.user!);
        _watchCurrentUser();
      } else if (hadSession) {
        _showToast(restored.message, error: true);
      }
    }

    if (!mounted) return;
    await _loadRecipes();
  }

  void _applyUser(AppUser user) {
    _isLoggedIn = true;
    _currentUserId = user.uid;
    _currentUserRole = user.role;
    _currentUserEmail = user.email;
    _currentUserName = user.name.trim().isEmpty ? 'Pengguna' : user.name.trim();
    _currentUserAvatar = user.avatar;
  }

  void _resetGuestState() {
    _isLoggedIn = false;
    _currentUserId = null;
    _currentUserRole = 'user';
    _currentUserName = 'Tamu';
    _currentUserEmail = 'guest@resepoma.id';
    _currentUserAvatar = null;
    _editingRecipe = null;
    _pendingUploadAfterLogin = false;
    _personalRecipes = [];
    _nextPersonalDoc = null;
    _loadingMorePersonal = false;
    _favoriteDates = {};
    _likedIds = {};
  }

  void _watchCurrentUser() {
    // Listener mengikuti sesi agar moderasi tidak menunggu pengguna login ulang.
    _profileSubscription?.cancel();
    final uid = _currentUserId;
    if (uid == null) return;
    _profileSubscription = AuthService.watchProfile(uid).listen((profile) {
      // Abaikan event sesi lama yang masih antre setelah pergantian akun atau logout.
      if (!mounted || _loggingOut || uid != _currentUserId) return;
      if (profile == null || !profile.isActive) {
        _handleLogout(
            message: profile?.accessDeniedMessage ??
                'Profil akun tidak ditemukan. Silakan hubungi admin.');
        return;
      }
      setState(() {
        _applyUser(profile);
        if (!profile.isAdmin && _currentMode == AppMode.admin) {
          _currentMode = AppMode.user;
        }
      });
    }, onError: (Object error) {
      if (mounted && uid == _currentUserId) {
        _handleLogout(message: AuthService.profileErrorMessage(error));
      }
    });
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    super.dispose();
  }

  /// Muat daftar resep dari Firestore.
  /// Data contoh hanya dipakai tanpa Firebase; kegagalan izin tidak disamarkan sebagai katalog kosong.
  ///
  /// [silent] dipakai tarik-untuk-menyegarkan: konten lama tetap tampil (tanpa
  /// spinner penuh) supaya state tab tidak dibongkar.
  Future<void> _loadRecipes({bool silent = false}) async {
    final request = ++_catalogRequest;
    setState(() {
      if (!silent) _loadingRecipes = true;
      _loadingMoreRecipes = false;
      _recipePage = null;
    });

    if (!FirebaseService.isReady) {
      setState(() {
        _recipes = MockData.getInitialRecipes()
            .map((recipe) => recipe.copyWith(
                isFavorite: false, isLiked: false, isMyRecipe: false))
            .toList();
        _offlineMode = true;
        _recipesError = null;
        _loadingRecipes = false;
      });
      _showToast(
          '${FirebaseService.humanError} Menampilkan resep contoh (mode offline).');
      return;
    }
    final uid = _currentUserId;
    bool isCurrent() => mounted && !_loggingOut &&
        uid == _currentUserId && request == _catalogRequest;
    try {
      final page = await RecipeService.fetchRecipes();
      if (!isCurrent()) return;
      final pageIds = page.recipes.map((r) => r.id).toList();
      final (dates, likes) = uid == null || pageIds.isEmpty
          ? (<String, DateTime>{}, <String>{})
          : await (
              RecipeService.fetchFavoriteDates(uid, recipeIds: pageIds),
              RecipeService.fetchLikedIds(uid, recipeIds: pageIds),
            ).wait;
      if (!isCurrent()) return;
      setState(() {
        _favoriteDates = dates;
        _likedIds = likes;
        _recipePage = page;
        _recipes = page.recipes.map(_withRecipeActivity).toList();
        _offlineMode = false;
        _recipesError = null;
        _loadingRecipes = false;
      });
    } catch (e) {
      if (!isCurrent()) return;
      setState(() {
        _loadingRecipes = false;
        _recipesError = RecipeService.errorMessage(_unwrapError(e));
      });
      _showToast(_recipesError!, error: true);
    }
    if (isCurrent() && _showsPersonalRecipes) await _loadPersonalRecipes();
  }

  Object _unwrapError(Object e) => switch (e) {
        ParallelWaitError(errors: (AsyncError? first, AsyncError? second)) =>
          first?.error ?? second?.error ?? e,
        ParallelWaitError(
          errors: (AsyncError? first, AsyncError? second, AsyncError? third),
        ) =>
          first?.error ?? second?.error ?? third?.error ?? e,
        _ => e,
      };

  Recipe _withRecipeActivity(Recipe recipe) => recipe.copyWith(
    isFavorite: _favoriteDates.containsKey(recipe.id),
    favoritedAt: _favoriteDates[recipe.id],
    isLiked: _likedIds.contains(recipe.id),
    isMyRecipe: _currentUserId != null && recipe.authorId == _currentUserId,
  );

  Future<void> _loadMoreRecipes() async {
    final next = _recipePage?.next;
    if (next == null || _loadingMoreRecipes || _loggingOut) return;
    final request = _catalogRequest;
    final uid = _currentUserId;
    bool isCurrent() => mounted && !_loggingOut &&
        uid == _currentUserId && request == _catalogRequest;
    setState(() => _loadingMoreRecipes = true);
    try {
      final page = await RecipeService.fetchRecipes(after: next);
      if (!isCurrent()) return;
      final loaded = _recipes.map((r) => r.id).toSet();
      final incoming = page.recipes.where((r) => loaded.add(r.id)).toList();
      final incomingIds = incoming.map((r) => r.id).toList();
      final (dates, likes) = uid == null || incomingIds.isEmpty
          ? (<String, DateTime>{}, <String>{})
          : await (
              RecipeService.fetchFavoriteDates(uid, recipeIds: incomingIds),
              RecipeService.fetchLikedIds(uid, recipeIds: incomingIds),
            ).wait;
      if (!isCurrent()) return;
      setState(() {
        _favoriteDates.addAll(dates);
        _likedIds.addAll(likes);
        _recipePage = page;
        _recipes.addAll(incoming.map(_withRecipeActivity));
      });
    } catch (e) {
      if (isCurrent()) {
        _showToast(RecipeService.errorMessage(_unwrapError(e)), error: true);
      }
    } finally {
      if (isCurrent()) setState(() => _loadingMoreRecipes = false);
    }
  }

  bool get _showsPersonalRecipes => _isLoggedIn && _currentMode == AppMode.user &&
      (_userNavIndex == 3 || _userNavIndex == 4);

  Future<void> _openUserTab(int index, {bool confirmUploadLeave = true}) async {
    if (_currentMode == AppMode.user && index == _userNavIndex) return;
    if (confirmUploadLeave && _currentMode == AppMode.user &&
        _userNavIndex == 2 && index != 2 && _uploadHasUnsavedChanges) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Tinggalkan halaman unggah resep?'),
          content: const Text(
              'Apakah yakin ingin meninggalkan proses unggah atau edit resep?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Tetap edit'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Ya'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    _personalRequest++;
    setState(() {
      _currentMode = AppMode.user;
      _userNavIndex = index;
<<<<<<< Updated upstream
      _visitedTabs.add(index);
=======
      _uploadHasUnsavedChanges = false;
>>>>>>> Stashed changes
      _personalRecipes = [];
      _nextPersonalDoc = null;
      _personalRecipesError = null;
      _loadingPersonalRecipes = false;
      _loadingMorePersonal = false;
    });
    if (_showsPersonalRecipes && !_loadingRecipes) _loadPersonalRecipes();
  }

  Future<void> _onUserNavTap(int index) async {
    await _openUserTab(index);
  }

  Future<void> _loadPersonalRecipes({bool more = false}) async {
    final uid = _currentUserId;
    if (uid == null || !RecipeService.isReady) return;
    if (more && (_loadingMorePersonal || _loadingPersonalRecipes || _nextPersonalDoc == null)) {
      return;
    }
    final request = more ? _personalRequest : ++_personalRequest;
    final index = _userNavIndex;
    final cursor = more ? _nextPersonalDoc : null;
    bool isCurrent() => mounted && !_loggingOut && uid == _currentUserId &&
        _showsPersonalRecipes && index == _userNavIndex && request == _personalRequest;
    setState(() {
      if (more) {
        _loadingMorePersonal = true;
      } else {
        _loadingPersonalRecipes = true;
        _nextPersonalDoc = null;
      }
      _personalRecipesError = null;
    });
    try {
      if (index == 3) {
        final favPage = await RecipeService.fetchFavoriteDatesPage(uid, after: cursor);
        if (!isCurrent()) return;
        final favIds = favPage.dates.keys.toList();
        // Tidak muncul di halaman pertama belum tentu berarti favorit dihapus.
        final idsToCheck = !more && favPage.next != null
            ? _recipes
                .map((recipe) => recipe.id)
                .where((id) => _favoriteDates.containsKey(id) &&
                    !favPage.dates.containsKey(id))
                .toList()
            : const <String>[];
        final (recipes, likes, checkedDates) = await (
          RecipeService.fetchRecipesById(favIds),
          RecipeService.fetchLikedIds(uid, recipeIds: favIds),
          RecipeService.fetchFavoriteDates(uid, recipeIds: idsToCheck),
        ).wait;
        if (!isCurrent()) return;
        setState(() {
          if (!more && favPage.next == null) {
            _favoriteDates = {...favPage.dates};
          } else {
            for (final id in idsToCheck) {
              _favoriteDates.remove(id);
            }
            _favoriteDates
              ..addAll(checkedDates)
              ..addAll(favPage.dates);
          }
          _likedIds.addAll(likes);
          _nextPersonalDoc = favPage.next;
          final mapped = recipes.map(_withRecipeActivity).toList();
          if (more) {
            final existing = _personalRecipes.map((r) => r.id).toSet();
            _personalRecipes.addAll(mapped.where((r) => existing.add(r.id)));
          } else {
            _personalRecipes = mapped;
          }
          _recipes = _recipes.map(_withRecipeActivity).toList();
        });
      } else {
        final ownPage = await RecipeService.fetchOwnRecipesPage(uid, after: cursor);
        if (!isCurrent()) return;
        final ownIds = ownPage.recipes.map((r) => r.id).toList();
        final (dates, likes) = ownIds.isEmpty
            ? (<String, DateTime>{}, <String>{})
            : await (
                RecipeService.fetchFavoriteDates(uid, recipeIds: ownIds),
                RecipeService.fetchLikedIds(uid, recipeIds: ownIds),
              ).wait;
        if (!isCurrent()) return;
        setState(() {
          _favoriteDates.addAll(dates);
          _likedIds.addAll(likes);
          _nextPersonalDoc = ownPage.next;
          final mapped = ownPage.recipes.map(_withRecipeActivity).toList();
          if (more) {
            final existing = _personalRecipes.map((r) => r.id).toSet();
            _personalRecipes.addAll(mapped.where((r) => existing.add(r.id)));
          } else {
            _personalRecipes = mapped;
          }
        });
      }
    } catch (e) {
      if (isCurrent()) {
        final message = RecipeService.errorMessage(_unwrapError(e));
        if (more) {
          _showToast(message);
        } else {
          setState(() => _personalRecipesError = message);
        }
      }
    } finally {
      if (isCurrent()) {
        setState(() {
          _loadingPersonalRecipes = false;
          _loadingMorePersonal = false;
        });
      }
    }
  }

  void _updateRecipeInLists(String id, Recipe? Function(Recipe) update) {
    for (final list in [_recipes, _personalRecipes]) {
      final index = list.indexWhere((r) => r.id == id);
      if (index == -1) continue;
      final recipe = update(list[index]);
      if (recipe == null) {
        list.removeAt(index);
      } else {
        list[index] = recipe;
      }
    }
  }

  void _showToast(String msg, {bool error = false}) {
    setState(() {
      _toastMessage = msg;
      _toastIsError = error;
    });
    Future.delayed(const Duration(milliseconds: 2800), () {
      if (mounted && _toastMessage == msg) {
        setState(() => _toastMessage = null);
      }
    });
  }

  void _onTapUpload() {
    _editingRecipe = null;
    if (!_isLoggedIn) {
      _showAuthRequiredSheet();
    } else {
      setState(() {
        _currentMode = AppMode.user;
        _userNavIndex = 2;
        _visitedTabs.add(2);
      });
    }
  }

  void _showAuthRequiredSheet({bool forUpload = true}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final colors = context.colors;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: context.primaryBadgeBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.lock_person,
                        color: context.primaryBadgeFg, size: 28),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Masuk Akun Diperlukan',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Untuk menyimpan favorit atau mengunggah resep, silakan masuk atau daftarkan akun terlebih dahulu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 13,
                        height: 1.4),
                  ),
                  const SizedBox(height: 22),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      setState(() {
                        _pendingUploadAfterLogin = forUpload;
                        _currentMode = AppMode.auth;
                        _authScreen = 'register';
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                    ),
                    child: const Text('Daftar Akun Baru (Registrasi)',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      setState(() {
                        _pendingUploadAfterLogin = forUpload;
                        _currentMode = AppMode.auth;
                        _authScreen = 'login';
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      side: BorderSide(color: colors.primary),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                    ),
                    child: Text('Sudah Punya Akun? Masuk',
                        style: TextStyle(
                            color: colors.primary, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Nanti Saja (Lanjut sebagai Tamu)',
                        style: TextStyle(color: colors.secondary)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _handleLoginSuccess(AppUser user) {
    if (_loggingOut) return;
    if (!user.isActive) {
      _handleLogout(message: user.accessDeniedMessage);
      return;
    }
    setState(() {
      _applyUser(user);
      _currentMode = AppMode.user;

      if (_pendingUploadAfterLogin) {
        _userNavIndex = 2; // Langsung diarahkan ke Unggah Resep!
        _visitedTabs.add(2);
        _pendingUploadAfterLogin = false;
        _showToast('Berhasil masuk! Silakan mulai membuat resep kreasi Anda.');
      } else {
        _showToast('Selamat datang, $_currentUserName!');
      }
    });
    _watchCurrentUser();
    // Muat ulang resep agar flag favorit & "Resep Saya" sesuai user login.
    _loadRecipes();
  }

  Future<void> _handleLogout({String? message}) async {
    if (_loggingOut || !mounted) return;
    _loggingOut = true;
    String? googleWarning;
    try {
      await AuthService.signOut();
    } catch (_) {
      if (AuthService.firebaseUser != null) {
        _loggingOut = false;
        _showToast('Gagal keluar dari akun. Silakan coba lagi.');
        return;
      }
      // Sesi Firebase sudah berakhir; kegagalan Google tidak mengembalikannya.
      googleWarning =
          'Namun, sesi Google belum dapat dibersihkan. Coba lagi saat memilih akun Google.';
    }
    if (!mounted) return;
    final subscription = _profileSubscription;
    _profileSubscription = null;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _resetGuestState();
      _userNavIndex = 0;
      _currentMode = AppMode.user;
      _loadingRecipes = false;
      _recipes = _recipes
          .map((r) => r.copyWith(isFavorite: false, isMyRecipe: false))
          .map((r) => r.copyWith(isLiked: false))
          .toList();
    });
    final logoutMessage =
        message ?? 'Anda telah keluar. Sekarang menjelajah sebagai Tamu.';
    _showToast(googleWarning == null
        ? logoutMessage
        : '$logoutMessage $googleWarning');
    await subscription?.cancel();
    _loggingOut = false;
    if (mounted) await _loadRecipes();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Apakah Anda yakin ingin logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _handleLogout();
  }

  Future<bool?> _toggleFavorite(String id) async {
    final uid = _currentUserId;
    if (!_isLoggedIn || uid == null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      _showAuthRequiredSheet(forUpload: false);
      return null;
    }

    if (_offlineMode || !FirebaseService.isReady) {
      _showToast('Favorit hanya bisa disimpan untuk resep dari database.');
      return null;
    }

    if (!_favoriteWrites.add((uid, id))) return null;
    final bool? newState;
    try {
      newState = await RecipeService.toggleFavorite(uid: uid, recipeId: id);
    } finally {
      _favoriteWrites.remove((uid, id));
    }

    if (!mounted || _loggingOut || uid != _currentUserId) return null;

    if (newState == null) {
      _showToast('Gagal memperbarui favorit. Periksa koneksi internet Anda.',
          error: true);
      return null;
    }

    var title = 'Resep';
    setState(() {
      if (newState == true) {
        _favoriteDates[id] = DateTime.now();
      } else {
        _favoriteDates.remove(id);
      }
      _updateRecipeInLists(id, (recipe) {
        title = recipe.title;
        return _withRecipeActivity(recipe);
      });
    });
    _showToast(newState
        ? '"$title" disimpan ke Favorit'
        : '"$title" dihapus dari Favorit');
    return newState;
  }

  void _selectRecipe(Recipe recipe) {
    RecipeDetailSheet.show(
      context,
      recipe: recipe,
      onToggleFavorite: () => _toggleFavorite(recipe.id),
      onShowToast: _showToast,
      currentUserId: _currentUserId,
      currentUserName: _currentUserName,
      onRecipeChanged: () => _refreshRecipe(recipe.id, isLiked: recipe.isLiked),
    );
  }

  Future<void> _refreshRecipe(String id, {bool? isLiked}) async {
    final uid = _currentUserId;
    if (isLiked != null) {
      if (isLiked) {
        _likedIds.add(id);
      } else {
        _likedIds.remove(id);
      }
    }
    try {
      final updated = await RecipeService.fetchRecipe(id);
      if (!mounted || _loggingOut || uid != _currentUserId) return;
      setState(() {
        _updateRecipeInLists(id, (_) => updated == null ? null : _withRecipeActivity(updated));
      });
    } catch (e) {
      if (mounted && !_loggingOut && uid == _currentUserId) {
        _showToast(RecipeService.errorMessage(e));
      }
    }
  }

  void _publishRecipe() {
    // Muat ulang dari database agar data terbaru tampil (termasuk kode resep).
    _openUserTab(0, confirmUploadLeave: false);
    _loadRecipes();
  }

  Future<void> _deleteRecipe(String id) async {
    final idx = _recipes.indexWhere((r) => r.id == id);
    final target = idx != -1 ? _recipes[idx] : null;

    if (!RecipeService.isReady || _offlineMode) {
      // Mode offline: hapus lokal saja.
      setState(() => _updateRecipeInLists(id, (_) => null));
      _showToast('Resep "${target?.title ?? ''}" dihapus (mode offline).');
      return;
    }

    final res = await RecipeService.deleteRecipe(id);

    if (!mounted) return;

    if (res.ok) {
      setState(() => _updateRecipeInLists(id, (_) => null));
      _showToast(
        res.message.isNotEmpty
            ? res.message
            : 'Resep "${target?.title ?? ''}" telah dihapus.',
      );
    } else {
      _showToast(
          res.message.isNotEmpty ? res.message : 'Gagal menghapus resep.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final isDesktopOrTablet = media.size.width > 600;

    Widget currentScreenWidget;
    if (_currentMode == AppMode.auth) {
      currentScreenWidget = _authScreen == 'login'
          ? LoginScreen(
              onLoginSuccess: _handleLoginSuccess,
              onNavigateToRegister: () =>
                  setState(() => _authScreen = 'register'),
              onBackToGuest: () => setState(() => _currentMode = AppMode.user),
              onShowToast: _showToast,
            )
          : RegisterScreen(
              onRegisterSuccess: _handleLoginSuccess,
              onNavigateToLogin: () => setState(() => _authScreen = 'login'),
              onBackToGuest: () => setState(() => _currentMode = AppMode.user),
              onShowToast: _showToast,
            );
    } else if (_currentMode == AppMode.admin) {
      if (_adminNavIndex == 0) {
        currentScreenWidget = AdminRecipesScreen(
          recipes: _recipes,
          onSelectRecipe: _selectRecipe,
          onDeleteRecipe: _deleteRecipe,
          onRecipeChanged: _refreshRecipe,
          onLoadMore: _recipePage?.next == null ? null : _loadMoreRecipes,
          loadingMore: _loadingMoreRecipes,
          onNavigateToUpload: _onTapUpload,
          onShowToast: _showToast,
        );
      } else if (_adminNavIndex == 1) {
        currentScreenWidget = AdminUsersScreen(onShowToast: _showToast);
      } else {
        currentScreenWidget = AdminSettingsScreen(
          userName: _currentUserName,
          userEmail: _currentUserEmail,
          userAvatar: _currentUserAvatar,
          onEditProfile: () => _openUserTab(4),
          onExitAdmin: () => _openUserTab(0),
          darkMode: widget.darkMode,
          onToggleDarkMode: widget.onToggleDarkMode,
          onLogoutAdmin: _confirmLogout,
          onShowToast: _showToast,
        );
      }
    } else {
<<<<<<< Updated upstream
      // IndexedStack menjaga state tiap tab: ketikan pencarian, posisi scroll,
      // dan isi form Unggah tidak hilang saat berpindah tab. Pembungkus Column
      // selalu ada agar IndexedStack tidak dibongkar-pasang saat ganti tab.
=======
      switch (_userNavIndex) {
        case 0:
          currentScreenWidget = BerandaScreen(
            recipes: _recipes,
            userName: _currentUserName,
            userId: _currentUserId,
            userAvatar: _currentUserAvatar,
            onOpenProfile: () => _openUserTab(4),
            onSelectRecipe: _selectRecipe,
            onToggleFavorite: _toggleFavorite,
            onNavigateToExplore: () => _openUserTab(1),
          );
          break;
        case 1:
          currentScreenWidget = EksplorScreen(
            recipes: _recipes,
            userId: _currentUserId,
            userAvatar: _currentUserAvatar,
            onOpenProfile: () => _openUserTab(4),
            onSelectRecipe: _selectRecipe,
            onToggleFavorite: _toggleFavorite,
            onShowToast: _showToast,
            onLoadMore: _recipePage?.next == null ? null : _loadMoreRecipes,
            loadingMore: _loadingMoreRecipes,
          );
          break;
        case 2:
          currentScreenWidget = UnggahResepScreen(
            key: ValueKey(_editingRecipe?.id),
            recipe: _editingRecipe,
            onPublishRecipe: _publishRecipe,
            userId: _currentUserId,
            userAvatar: _currentUserAvatar,
            onOpenProfile: () => _openUserTab(4),
            onShowToast: _showToast,
            onUnsavedChangesChanged: (hasChanges) {
              if (_uploadHasUnsavedChanges != hasChanges) {
                setState(() => _uploadHasUnsavedChanges = hasChanges);
              }
            },
          );
          break;
        case 3:
          currentScreenWidget = FavoritScreen(
            recipes: _personalRecipes,
            userId: _currentUserId,
            userAvatar: _currentUserAvatar,
            onOpenProfile: () => _openUserTab(4),
            onSelectRecipe: _selectRecipe,
            onToggleFavorite: _toggleFavorite,
            onShowToast: _showToast,
            onLoadMore: _nextPersonalDoc == null
                ? null
                : () => _loadPersonalRecipes(more: true),
            loadingMore: _loadingMorePersonal,
          );
          break;
        case 4:
        default:
          currentScreenWidget = ProfilScreen(
            recipes: _personalRecipes,
            isLoggedIn: _isLoggedIn,
            isAdmin: _currentUserRole == 'admin',
            userId: _currentUserId,
            userName: _currentUserName,
            userEmail: _currentUserEmail,
            userAvatar: _currentUserAvatar,
            darkMode: widget.darkMode,
            onToggleDarkMode: widget.onToggleDarkMode,
            onSelectRecipe: _selectRecipe,
            onDeleteRecipe: _deleteRecipe,
            onLoadMore: _nextPersonalDoc == null
                ? null
                : () => _loadPersonalRecipes(more: true),
            loadingMore: _loadingMorePersonal,
            onEditRecipe: (recipe) {
              if (!_isLoggedIn || !recipe.isMyRecipe || _offlineMode) {
                _showToast(
                    'Hanya resep milik Anda di database yang bisa diedit.');
                return;
              }
              setState(() {
                _editingRecipe = recipe;
                _userNavIndex = 2;
              });
            },
            onNavigateToUpload: _onTapUpload,
            onNavigateToFavorites: () => _openUserTab(3),
            onNavigateToAdmin: () {
              if (_currentUserRole != 'admin') {
                _showToast('Halaman admin hanya untuk akun dengan role Admin.');
                return;
              }
              setState(() {
                _currentMode = AppMode.admin;
                _adminNavIndex = 0;
              });
              _loadRecipes();
            },
            onLogout: _confirmLogout,
            onUpdateProfile: (name, email, updated) {
              setState(() {
                if (updated != null) _applyUser(updated);
                _currentUserName = name;
                _currentUserEmail = email;
              });
            },
            onLogin: () => setState(() {
              _pendingUploadAfterLogin = false;
              _currentMode = AppMode.auth;
              _authScreen = 'login';
            }),
            onShowToast: _showToast,
          );
          break;
      }
    }

    if (_showsPersonalRecipes) {
>>>>>>> Stashed changes
      currentScreenWidget = Column(
        children: [
          if (_showsPersonalRecipes && _loadingPersonalRecipes)
            const LinearProgressIndicator(),
          if (_showsPersonalRecipes && _personalRecipesError != null)
            ListTile(
              title: Text(_personalRecipesError!),
              trailing: TextButton(
                onPressed: _loadPersonalRecipes,
                child: const Text('Coba lagi'),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _userNavIndex,
              children: [
                for (var i = 0; i < 5; i++)
                  _visitedTabs.contains(i)
                      ? _buildUserTab(i)
                      : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      );
    }

    final mobileAppShell = PopScope<Object?>(
      canPop: _currentMode != AppMode.user || _userNavIndex != 2 ||
          !_uploadHasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentMode == AppMode.user && _userNavIndex == 2 &&
            _uploadHasUnsavedChanges) {
          _openUserTab(0);
        }
      },
      child: Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: _loadingRecipes && _currentMode == AppMode.user
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text(
                          'Memuat resep dari database...',
                          style: TextStyle(
                              color: AppColors.secondary, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                : _currentMode == AppMode.user &&
                        (_userNavIndex == 0 || _userNavIndex == 1) &&
                        _recipes.isEmpty && _recipesError != null
                    ? Center(child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_recipesError!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadRecipes,
                            child: const Text('Coba muat resep lagi'),
                          ),
                        ],
                      ))
                    : currentScreenWidget,
          ),

          // Floating Toast
          Positioned(
            bottom: 24,
            left: 20,
            right: 20,
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: context.motionSlow,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                            begin: const Offset(0, 0.3), end: Offset.zero)
                        .animate(animation),
                    child: child,
                  ),
                ),
                child: _toastMessage == null
                    ? const SizedBox.shrink()
                    : Center(
                        child: Container(
                          key: ValueKey(_toastMessage),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.inverseSurface,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _toastIsError
                                    ? Icons.error_outline
                                    : Icons.check_circle,
                                color: _toastIsError
                                    ? AppColors.darkError
                                    : AppColors.primaryFixedDim,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _toastMessage!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
      ),
    );

    if (!isDesktopOrTablet) {
      return mobileAppShell;
    }

    // Responsive Desktop / Tablet Wrapper: centers the mobile phone shell cleanly
    return Scaffold(
      backgroundColor:
          widget.darkMode ? const Color(0xFF0A0A0C) : const Color(0xFFE2DFE8),
      body: Center(
        child: Container(
          width: 430,
          margin: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 36,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: mobileAppShell,
        ),
      ),
    );
  }

  Widget _buildUserTab(int index) {
    switch (index) {
      case 0:
        return BerandaScreen(
          recipes: _recipes,
          userName: _currentUserName,
          userId: _currentUserId,
          userAvatar: _currentUserAvatar,
          onOpenProfile: () => _openUserTab(4),
          onSelectRecipe: _selectRecipe,
          onToggleFavorite: _toggleFavorite,
          onNavigateToExplore: () => _openUserTab(1),
          onRefresh: () => _loadRecipes(silent: true),
        );
      case 1:
        return EksplorScreen(
          recipes: _recipes,
          userId: _currentUserId,
          userAvatar: _currentUserAvatar,
          onOpenProfile: () => _openUserTab(4),
          onSelectRecipe: _selectRecipe,
          onToggleFavorite: _toggleFavorite,
          onShowToast: _showToast,
          onLoadMore: _recipePage?.next == null ? null : _loadMoreRecipes,
          loadingMore: _loadingMoreRecipes,
          onRefresh: () => _loadRecipes(silent: true),
        );
      case 2:
        return UnggahResepScreen(
          key: ValueKey(_editingRecipe?.id),
          recipe: _editingRecipe,
          onPublishRecipe: _publishRecipe,
          userId: _currentUserId,
          userAvatar: _currentUserAvatar,
          onOpenProfile: () => _openUserTab(4),
          onShowToast: _showToast,
        );
      case 3:
        return FavoritScreen(
          recipes: _personalRecipes,
          userId: _currentUserId,
          userAvatar: _currentUserAvatar,
          onOpenProfile: () => _openUserTab(4),
          onSelectRecipe: _selectRecipe,
          onToggleFavorite: _toggleFavorite,
          onShowToast: _showToast,
          onLoadMore: _nextPersonalDoc == null
              ? null
              : () => _loadPersonalRecipes(more: true),
          loadingMore: _loadingMorePersonal,
          onRefresh: () async {
            await _loadRecipes(silent: true);
            await _loadPersonalRecipes();
          },
        );
      case 4:
      default:
        return ProfilScreen(
          recipes: _personalRecipes,
          isLoggedIn: _isLoggedIn,
          isAdmin: _currentUserRole == 'admin',
          userId: _currentUserId,
          userName: _currentUserName,
          userEmail: _currentUserEmail,
          userAvatar: _currentUserAvatar,
          darkMode: widget.darkMode,
          onToggleDarkMode: widget.onToggleDarkMode,
          onSelectRecipe: _selectRecipe,
          onDeleteRecipe: _deleteRecipe,
          onLoadMore: _nextPersonalDoc == null
              ? null
              : () => _loadPersonalRecipes(more: true),
          loadingMore: _loadingMorePersonal,
          onEditRecipe: (recipe) {
            if (!_isLoggedIn || !recipe.isMyRecipe || _offlineMode) {
              _showToast(
                  'Hanya resep milik Anda di database yang bisa diedit.');
              return;
            }
            setState(() {
              _editingRecipe = recipe;
              _userNavIndex = 2;
              _visitedTabs.add(2);
            });
          },
          onNavigateToUpload: _onTapUpload,
          onNavigateToFavorites: () => _openUserTab(3),
          onNavigateToAdmin: () {
            if (_currentUserRole != 'admin') {
              _showToast('Halaman admin hanya untuk akun dengan role Admin.');
              return;
            }
            setState(() {
              _currentMode = AppMode.admin;
              _adminNavIndex = 0;
            });
            _loadRecipes();
          },
          onLogout: _confirmLogout,
          onUpdateProfile: (name, email, updated) {
            setState(() {
              if (updated != null) _applyUser(updated);
              _currentUserName = name;
              _currentUserEmail = email;
            });
          },
          onLogin: () => setState(() {
            _pendingUploadAfterLogin = false;
            _currentMode = AppMode.auth;
            _authScreen = 'login';
          }),
          onShowToast: _showToast,
        );
    }
  }

  Widget? _buildBottomNav() {
    if (_currentMode == AppMode.auth) return null;
    final colors = context.colors;

    if (_currentMode == AppMode.admin) {
      return Container(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: BottomNavigationBar(
            currentIndex: _adminNavIndex,
            onTap: (index) => setState(() => _adminNavIndex = index),
            selectedItemColor: colors.primary,
            unselectedItemColor: colors.secondary,
            backgroundColor: Colors.transparent,
            elevation: 0,
            type: BottomNavigationBarType.fixed,
            items: const [
              BottomNavigationBarItem(
                  icon: Icon(Icons.menu_book), label: 'Resep'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.group), label: 'Pengguna'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.tune), label: 'Pengaturan'),
            ],
          ),
        ),
      );
    }

    // User Mode Navigation Bar
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home, 'Beranda', 0),
              _buildNavItem(Icons.explore, 'Eksplor', 1),
              // Center Add Recipe FAB with Auth Guard!
              Tooltip(
                message: 'Unggah resep',
                child: Semantics(
                  button: true,
                  label: 'Unggah resep',
                  child: GestureDetector(
                    onTap: _onTapUpload,
                    child: AnimatedContainer(
                      duration: context.motionFast,
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _userNavIndex == 2
                            ? colors.primary
                            : colors.surfaceContainerHigh,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colors.primary.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.add,
                        color: _userNavIndex == 2
                            ? Colors.white
                            : colors.onSurface,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
              _buildNavItem(Icons.favorite, 'Favorit', 3),
              _buildNavItem(Icons.person, 'Profil', 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final active = _userNavIndex == index;
    final colors = context.colors;
    return InkWell(
      onTap: () => _onUserNavTap(index),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: active ? 1.12 : 1,
              duration: context.motionFast,
              child: Icon(
                icon,
                color: active ? colors.primary : colors.onSurfaceVariant,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: context.motionFast,
              style: TextStyle(
                color: active ? colors.primary : colors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: active ? FontWeight.bold : FontWeight.w500,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}
