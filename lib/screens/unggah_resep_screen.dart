import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/recipe_model.dart';
import '../services/firebase_service.dart';
import '../services/recipe_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/page_header.dart';

class UnggahResepScreen extends StatefulWidget {
  final Recipe? recipe;
  final VoidCallback onPublishRecipe;
  final String? userId;
  final String? userAvatar;
  final VoidCallback? onOpenProfile;
  final ToastCallback? onShowToast;
  final ValueChanged<bool>? onUnsavedChangesChanged;

  const UnggahResepScreen({
    super.key,
    this.recipe,
    required this.onPublishRecipe,
    this.userId,
    this.userAvatar,
    this.onOpenProfile,
    this.onShowToast,
    this.onUnsavedChangesChanged,
  });

  @override
  State<UnggahResepScreen> createState() => _UnggahResepScreenState();
}

class _UnggahResepScreenState extends State<UnggahResepScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _servingsController = TextEditingController();
  String? _difficulty;

  String _selectedCategory = '';
  final List<String> _categories = [
    'Asian Food',
    'Western',
    'Healthy Diet',
    'Dessert',
    'Nusantara'
  ];

  String _heroPhoto = '';
  List<String> _subPhotos = [];

  final List<Ingredient> _ingredients = [];

  final List<CookingStep> _steps = [];

  bool _isPublishing = false;
  Object? _draftVersion;
  late String _initialFormSignature;
  bool? _lastReportedUnsavedChanges;

  String get _formSignature => jsonEncode({
        'title': _titleController.text,
        'description': _descController.text,
        'time': _timeController.text,
        'servings': _servingsController.text,
        'difficulty': _difficulty,
        'category': _selectedCategory,
        'heroPhoto': _heroPhoto,
        'subPhotos': _subPhotos,
        'ingredients': _ingredients
            .map((item) => [item.name, item.amount])
            .toList(),
        'steps': _steps.map((step) => [step.title, step.description]).toList(),
      });

  bool get _hasUnsavedChanges => _formSignature != _initialFormSignature;

  @override
  void initState() {
    super.initState();
    final recipe = widget.recipe;
    if (recipe == null) {
      _initialFormSignature = _formSignature;
      _restoreDraft();
      return;
    }
    _titleController.text = recipe.title;
    _descController.text = recipe.description;
    _timeController.text = recipe.time;
    _servingsController.text = recipe.servings;
    _difficulty = const ['Mudah', 'Sedang', 'Sulit'].contains(recipe.difficulty)
        ? recipe.difficulty : null;
    _selectedCategory = recipe.category;
    if (!_categories.contains(recipe.category)) {
      _categories.add(recipe.category);
    }
    _heroPhoto = AppCachedImage.isNetworkSource(recipe.image) ? recipe.image : '';
    _subPhotos = (recipe.secondaryImages ?? const <String>[])
        .where(AppCachedImage.isNetworkSource)
        .toList();
    _ingredients.addAll(recipe.ingredients);
    _steps.addAll(recipe.steps);
    _initialFormSignature = _formSignature;
  }

  Future<void> _restoreDraft() async {
    final uid = widget.userId;
    if (uid == null || !RecipeService.isReady) return;
    try {
      final draft = await RecipeService.fetchDraft(uid);
      if (!mounted || draft == null || widget.userId != uid ||
          _titleController.text.isNotEmpty || _descController.text.isNotEmpty ||
          _timeController.text.isNotEmpty || _servingsController.text.isNotEmpty ||
          _selectedCategory.isNotEmpty || _difficulty != null ||
          _ingredients.isNotEmpty || _steps.isNotEmpty ||
          _heroPhoto.isNotEmpty || _subPhotos.isNotEmpty) {
        return;
      }
      setState(() {
        _titleController.text = draft['title'] as String? ?? '';
        _descController.text = draft['description'] as String? ?? '';
        _selectedCategory = draft['category'] as String? ?? '';
        if (_selectedCategory.isNotEmpty && !_categories.contains(_selectedCategory)) {
          _categories.add(_selectedCategory);
        }
        _timeController.text = draft['cookTime'] as String? ?? '';
        _servingsController.text = draft['servings'] as String? ?? '';
        final savedDifficulty = draft['difficulty'] as String?;
        _difficulty = const ['Mudah', 'Sedang', 'Sulit'].contains(savedDifficulty)
            ? savedDifficulty
            : null;
        final ingredients = draft['ingredients'] as List? ?? [];
        for (var i = 0; i < ingredients.length; i++) {
          _ingredients.add(Ingredient.fromFirestore(
              Map<String, dynamic>.from(ingredients[i] as Map), fallbackId: 'ing-$i'));
        }
        final steps = draft['steps'] as List? ?? [];
        for (var i = 0; i < steps.length; i++) {
          _steps.add(CookingStep.fromFirestore(
              Map<String, dynamic>.from(steps[i] as Map), fallbackId: 'step-$i'));
        }
        _draftVersion = RecipeService.draftVersion(draft);
        _initialFormSignature = _formSignature;
      });
    } catch (_) {
      if (mounted) widget.onShowToast?.call('Draf belum dapat dimuat.', error: true);
    }
  }

  Future<void> _saveDraft({bool force = false}) async {
    final uid = widget.userId;
    if (uid == null || _isPublishing) return;
    setState(() => _isPublishing = true);
    final saved = await RecipeService.saveDraft(uid, {
      'title': _titleController.text.trim(),
      'description': _descController.text.trim(),
      'category': _selectedCategory,
      'cookTime': _timeController.text.trim(),
      'servings': _servingsController.text.trim(),
      'difficulty': _difficulty ?? '',
      'ingredients': _ingredients.map((item) =>
          {'name': item.name, 'amount': item.amount}).toList(),
      'steps': _steps.map((item) =>
          {'title': item.title, 'description': item.description}).toList(),
    }, expectedVersion: _draftVersion, force: force);
    if (!mounted) return;
    setState(() => _isPublishing = false);
    if (saved.conflict) {
      final overwrite = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Draf versi lebih baru'),
          content: const Text(
              'Draf di perangkat lain lebih baru. Timpa dengan isi di perangkat ini?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Batal')),
            TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Timpa')),
          ],
        ),
      );
      if (overwrite == true && mounted) await _saveDraft(force: true);
      return;
    }
    if (saved.result.ok) _draftVersion = saved.revision;
    widget.onShowToast?.call(saved.result.message, error: !saved.result.ok);
  }

  Future<void> _pickHeroPhoto() async {
    final source = await _showImageSourceSheet();
    if (source == null) return;
    final file = await StorageService.pickImage(source: source);
    if (file == null || !mounted) return;
    setState(() => _heroPhoto = file.path);
    widget.onShowToast?.call('Foto utama resep berhasil diperbarui');
  }

  Future<void> _pickSubPhoto() async {
    final source = await _showImageSourceSheet();
    if (source == null) return;
    if (_subPhotos.length >= 2) {
      widget.onShowToast?.call('Maksimal 2 foto pendamping.', error: true);
      return;
    }
    final file = await StorageService.pickImage(source: source);
    if (file == null || !mounted) return;
    // Foto pertama mengisi slot utama agar validasi unggah tidak menolak
    // padahal pengguna sudah memilih foto.
    final asHero = _heroPhoto.isEmpty;
    setState(() {
      if (asHero) {
        _heroPhoto = file.path;
      } else {
        _subPhotos = [..._subPhotos, file.path];
      }
    });
    widget.onShowToast?.call(asHero
        ? 'Foto utama resep berhasil diperbarui'
        : 'Foto pendamping resep diperbarui');
  }

  Future<ImageSource?> _showImageSourceSheet() {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final colors = context.colors;
        // Material, bukan Container berwarna: ListTile di dalam DecoratedBox
        // memicu assertion dan menelan tap di build debug.
        return Material(
          color: colors.surfaceContainerLowest,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.outline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Pilih Sumber Foto',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: Icon(Icons.photo_library_outlined,
                        color: colors.primary),
                    title: const Text('Pilih dari Galeri'),
                    onTap: () => Navigator.pop(context, ImageSource.gallery),
                  ),
                  ListTile(
                    leading: Icon(Icons.photo_camera_outlined,
                        color: colors.primary),
                    title: const Text('Ambil dengan Kamera'),
                    onTap: () => Navigator.pop(context, ImageSource.camera),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Batal',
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

  /// Kembalikan URL siap pakai: foto http dibiarkan, foto lokal diunggah
  /// ke Supabase Storage. Kegagalan upload ditampilkan tanpa menghapus file.
  Future<String> _resolvePhoto(String photo) async {
    if (photo.isEmpty) {
      throw const ImageUploadException('Pilih foto resep terlebih dahulu.');
    }
    if (AppCachedImage.isNetworkSource(photo)) return photo;
    return StorageService.uploadImage(
      XFile(photo),
      bucket: 'recipe-images',
      uid: widget.userId!,
    );
  }

  Future<void> _addIngredientDialog([Ingredient? ingredient]) async {
    if (ingredient == null &&
        _ingredients.length >= RecipeService.maxRecipeRows) {
      widget.onShowToast?.call(
          'Maksimal ${RecipeService.maxRecipeRows} bahan per resep.',
          error: true);
      return;
    }
    var name = ingredient?.name ?? '';
    var amount = ingredient?.amount ?? '';

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            ingredient == null ? 'Tambah Bahan Masakan' : 'Edit Bahan Masakan',
            style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: ingredient?.name,
                onChanged: (value) => name = value,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                    labelText: 'Nama Bahan (mis. Rumput Laut)'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: ingredient?.amount,
                onChanged: (value) => amount = value,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                    labelText: 'Takaran (mis. 2 lembar)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (name.trim().isEmpty) {
                widget.onShowToast?.call('Mohon isi nama bahan terlebih dahulu.', error: true);
                return;
              }
              setState(() {
                final updated = Ingredient(
                  id: ingredient?.id ??
                      DateTime.now().millisecondsSinceEpoch.toString(),
                  name: name.trim(),
                  amount: amount.trim().isEmpty ? 'Secukupnya' : amount.trim(),
                );
                if (ingredient == null) {
                  _ingredients.add(updated);
                } else {
                  _ingredients[_ingredients.indexOf(ingredient)] = updated;
                }
              });
              Navigator.pop(context);
              widget.onShowToast?.call('Bahan masakan disimpan');
            },
            child: Text(ingredient == null ? 'Tambah' : 'Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _addStepDialog([CookingStep? step]) async {
    if (step == null && _steps.length >= RecipeService.maxRecipeRows) {
      widget.onShowToast?.call(
          'Maksimal ${RecipeService.maxRecipeRows} langkah per resep.',
          error: true);
      return;
    }
    var title = step?.title ?? '';
    var description = step?.description ?? '';

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
            step == null ? 'Tambah Langkah Memasak' : 'Edit Langkah Memasak',
            style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: step?.title,
                onChanged: (value) => title = value,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                    labelText: 'Judul Langkah (mis. Penyajian)'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                initialValue: step?.description,
                onChanged: (value) => description = value,
                maxLines: 3,
                decoration:
                    const InputDecoration(labelText: 'Instruksi Langkah'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (description.trim().isEmpty && title.trim().isEmpty) {
                widget.onShowToast?.call('Mohon isi judul atau instruksi langkah.',
                    error: true);
                return;
              }
              setState(() {
                final updated = CookingStep(
                  id: step?.id ??
                      DateTime.now().millisecondsSinceEpoch.toString(),
                  title: title.trim().isEmpty
                      ? 'Tahap Memasak ${_steps.length + 1}'
                      : title.trim(),
                  description: description.trim().isEmpty
                      ? 'Lanjutkan proses memasak.'
                      : description.trim(),
                );
                if (step == null) {
                  _steps.add(updated);
                } else {
                  _steps[_steps.indexOf(step)] = updated;
                }
              });
              Navigator.pop(context);
              widget.onShowToast?.call('Langkah memasak disimpan');
            },
            child: Text(step == null ? 'Tambah' : 'Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePublish() async {
    if (_titleController.text.trim().isEmpty) {
      widget.onShowToast?.call('Mohon isi nama resep terlebih dahulu', error: true);
      return;
    }
    if (_titleController.text.trim().length > 60) {
      widget.onShowToast?.call('Nama resep maksimal 60 karakter.', error: true);
      return;
    }
    if (_ingredients.length > RecipeService.maxRecipeRows ||
        _steps.length > RecipeService.maxRecipeRows) {
      widget.onShowToast?.call('Maksimal ${RecipeService.maxRecipeRows} bahan dan langkah per resep.', error: true);
      return;
    }
    if (_selectedCategory.isEmpty || _timeController.text.trim().isEmpty ||
        _servingsController.text.trim().isEmpty ||
        (_difficulty == null && widget.recipe == null) ||
        _ingredients.isEmpty || _steps.isEmpty || _heroPhoto.isEmpty) {
      widget.onShowToast?.call(
          'Lengkapi kategori, waktu, porsi, tingkat kesulitan, bahan, langkah, dan foto resep.',
          error: true);
      return;
    }
    if (widget.userId == null) {
      widget.onShowToast?.call('Masuk akun terlebih dahulu untuk menerbitkan resep.',
          error: true);
      return;
    }
    if (!RecipeService.isReady) {
      widget.onShowToast?.call(FirebaseService.humanError, error: true);
      return;
    }
    if (_isPublishing) return;

    final draftVersion = _draftVersion;
    setState(() => _isPublishing = true);

    // 1) Unggah foto lokal ke Supabase Storage; URL lama tetap dipakai.
    late final String heroUrl;
    final galleryUrls = <String>[];
    try {
      heroUrl = await _resolvePhoto(_heroPhoto);
      if (!mounted) return;
      // Simpan URL hasil upload agar percobaan ulang tidak mengunggah file yang sama.
      _heroPhoto = heroUrl;
      for (var i = 0; i < _subPhotos.length; i++) {
        // Entri kosong (mis. sisa tukar foto utama) tidak boleh menggagalkan unggah.
        if (_subPhotos[i].isEmpty) continue;
        final url = await _resolvePhoto(_subPhotos[i]);
        if (!mounted) return;
        _subPhotos[i] = url;
        galleryUrls.add(url);
      }
    } on ImageUploadException catch (e) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      widget.onShowToast?.call(
        '${e.message} Resep belum disimpan. File yang sudah terunggah tetap di Supabase dan tidak dihapus.',
        error: true,
      );
      return;
    }

    // 2) Simpan dokumen resep ke Firestore.
    final res = await RecipeService.saveRecipe(
      recipeId: widget.recipe?.id,
      authorId: widget.userId!,
      title: _titleController.text.trim(),
      description: _descController.text.trim(),
      category: _selectedCategory,
      cookTime: _timeController.text.trim(),
      servings: _servingsController.text.trim(),
      difficulty: _difficulty ?? widget.recipe?.difficulty ?? '',
      image: heroUrl,
      images: galleryUrls,
      ingredients: _ingredients
          .map((i) => {'name': i.name, 'amount': i.amount})
          .toList(),
      steps: _steps
          .map((s) => {'title': s.title, 'description': s.description})
          .toList(),
    );

    if (!mounted) return;

    if (res.ok) {
      final draftResult = widget.recipe == null && draftVersion != null
          ? await RecipeService.deleteDraft(widget.userId!, expectedVersion: draftVersion)
          : const ServiceResult(ok: true);
      if (!mounted) return;
      setState(() => _isPublishing = false);
      widget.onPublishRecipe();
      widget.onShowToast?.call(
        widget.recipe == null
            ? 'Resep "${_titleController.text.trim()}" berhasil dipublikasikan! '
              '(Kode: ${res.code ?? ''})${draftResult.ok ? '' : ' Draf belum dihapus: ${draftResult.message}'}'
            : 'Perubahan resep berhasil disimpan ke database.',
      );
      // Bersihkan form
      _titleController.clear();
      _descController.clear();
      _timeController.clear();
      _servingsController.clear();
      setState(() {
        _selectedCategory = '';
        _difficulty = null;
        _heroPhoto = '';
        _subPhotos = [];
        _draftVersion = null;
        _ingredients.clear();
        _steps.clear();
      });
    } else {
      setState(() => _isPublishing = false);
      widget.onShowToast?.call(
        'Resep gagal disimpan ke Firestore. ${res.message} '
        'File yang sudah terunggah tetap di Supabase dan tidak dihapus. Silakan coba simpan lagi.',
        error: true,
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _timeController.dispose();
    _servingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasUnsavedChanges = _hasUnsavedChanges;
    if (_lastReportedUnsavedChanges != hasUnsavedChanges) {
      _lastReportedUnsavedChanges = hasUnsavedChanges;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onUnsavedChangesChanged?.call(hasUnsavedChanges);
        }
      });
    }
    final form = ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      children: [
        PageHeader(
          title: widget.recipe == null ? 'Unggah Resep' : 'Edit Resep',
          userId: widget.userId,
          avatarUrl: widget.userAvatar,
          onAvatarTap: widget.onOpenProfile,
        ),
        const SizedBox(height: 16),

        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: context.primaryBadgeBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.local_fire_department,
                      color: context.primaryBadgeFg, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    'KREASI DAPUR',
                    style: TextStyle(
                      color: context.primaryBadgeFg,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.recipe == null
                  ? 'Bagikan kelezatan dan rahasia racikan bumbu spesialmu ke komunitas kuliner.'
                  : 'Perbarui resep Anda, lalu simpan perubahan.',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ),
        if (widget.recipe?.verified == true) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Menyimpan perubahan pada resep terverifikasi akan mencabut tanda verifikasi sampai ditinjau ulang admin.',
                    style:
                        TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: context.platterSurface,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.add_a_photo,
                          color: AppColors.primaryFixedDim, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'FOTO UTAMA RESEP',
                        style: TextStyle(
                          color: AppColors.primaryFixedDim,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white12,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Maks. 3 Foto',
                      style: TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              Tooltip(
                message: 'Pilih foto utama resep',
                child: GestureDetector(
                  onTap: _pickHeroPhoto,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 150,
                        height: 150,
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [AppColors.primary, Colors.white24],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: AppCachedImage(
                          imageUrl: _heroPhoto,
                          isCircle: true,
                          allowLocal: true,
                        ),
                      ),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.camera_alt,
                              color: Colors.white, size: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ..._subPhotos.map((photo) {
                    return Tooltip(
                      message: 'Jadikan foto utama',
                      child: GestureDetector(
                        onTap: () {
                          final prev = _heroPhoto;
                          setState(() {
                            _heroPhoto = photo;
                            _subPhotos = _subPhotos
                                .map((p) => p == photo ? prev : p)
                                .toList();
                          });
                        },
                        child: Container(
                          width: 44,
                          height: 44,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: Colors.white24, width: 1.5),
                          ),
                          child: AppCachedImage(
                            imageUrl: photo,
                            isCircle: true,
                            allowLocal: true,
                          ),
                        ),
                      ),
                    );
                  }),
                  Tooltip(
                    message: 'Tambah foto pendamping',
                    child: GestureDetector(
                      onTap: _pickSubPhoto,
                      child: Container(
                        width: 44,
                        height: 44,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: const BoxDecoration(
                          color: Colors.white12,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add,
                            color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Format JPG, PNG atau WebP (Rasio 1:1 direkomendasikan)',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.edit_note, color: colors.primary, size: 22),
                  const SizedBox(width: 8),
                  Text('Detail Resep',
                      style: Theme.of(context).textTheme.headlineSmall),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Nama Resep *',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: colors.onSurface)),
                  Text(
                    '${_titleController.text.length}/60',
                    style: TextStyle(color: colors.outline, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _titleController,
                maxLength: 60,
                buildCounter: (context,
                        {required currentLength,
                        required isFocused,
                        maxLength}) =>
                    null,
                onChanged: (val) => setState(() {}),
                decoration: const InputDecoration(
                    hintText: 'Misal: Nasi Lemak Sambal Sotong'),
              ),
              const SizedBox(height: 14),

              Text('Deskripsi Singkat',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: colors.onSurface)),
              const SizedBox(height: 6),
              TextField(
                controller: _descController,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText:
                      'Ceritakan keistimewaan rasa atau momen yang pas untuk resep ini...',
                ),
              ),
              const SizedBox(height: 16),

              Text('Kategori Masakan',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: colors.onSurface)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _categories.map((cat) {
                    final active = _selectedCategory == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: active,
                        onSelected: (val) {
                          if (val) setState(() => _selectedCategory = cat);
                        },
                        selectedColor: context.activeChipBg,
                        backgroundColor: colors.surfaceContainerHigh,
                        labelStyle: TextStyle(
                          color:
                              active ? Colors.white : colors.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide.none,
                        ),
                        showCheckmark: false,
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 18),

              Row(
                children: [
                  _buildMetricInput(context, 'Waktu', Icons.timer,
                      colors.primary, _timeController),
                  const SizedBox(width: 8),
                  _buildMetricInput(context, 'Porsi', Icons.group,
                      AppColors.tertiaryContainer, _servingsController),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.equalizer,
                              color: colors.primary, size: 20),
                          const SizedBox(height: 4),
                          Text('Tingkat',
                              style: TextStyle(
                                  color: colors.secondary, fontSize: 11)),
                          DropdownButtonFormField<String>(
                            key: ValueKey(_difficulty),
                            initialValue: _difficulty,
                            isExpanded: true,
                            hint: Text(widget.recipe?.difficulty ?? 'Pilih',
                                style: const TextStyle(fontSize: 12)),
                            decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                contentPadding:
                                    EdgeInsets.symmetric(vertical: 4),
                                filled: false),
                            items: const ['Mudah', 'Sedang', 'Sulit']
                                .map((value) => DropdownMenuItem(
                                    value: value,
                                    child: Text(value,
                                        style: const TextStyle(fontSize: 12))))
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _difficulty = value),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03), blurRadius: 10),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.kitchen, color: colors.primary, size: 20),
                      const SizedBox(width: 8),
                      Text('Bahan-Bahan',
                          style: Theme.of(context).textTheme.headlineSmall),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: context.primaryBadgeBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_ingredients.length} Bahan',
                      style: TextStyle(
                        color: context.primaryBadgeFg,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ..._ingredients.asMap().entries.map((entry) {
                final idx = entry.key;
                final ing = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.primaryBadgeBg,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(
                            color: context.primaryBadgeFg,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ing.name,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: colors.onSurface),
                            ),
                            Text(
                              ing.amount,
                              style: TextStyle(
                                  color: context.primaryBadgeFg, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _addIngredientDialog(ing),
                        tooltip: 'Edit bahan',
                        icon: Icon(Icons.edit_outlined,
                            size: 18, color: colors.onSurfaceVariant),
                      ),
                      IconButton(
                        tooltip: 'Hapus bahan',
                        onPressed: () {
                          setState(() => _ingredients.remove(ing));
                        },
                        icon: Icon(Icons.close,
                            color: colors.outline, size: 18),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _addIngredientDialog(),
                icon: Icon(Icons.add_circle, color: colors.primary, size: 18),
                label: Text(
                  'Tambah Bahan Masakan',
                  style: TextStyle(
                      color: colors.primary, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  side: BorderSide(color: context.primaryBadgeBg),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03), blurRadius: 10),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.format_list_numbered,
                          color: colors.primary, size: 20),
                      const SizedBox(width: 8),
                      Text('Langkah Memasak',
                          style: Theme.of(context).textTheme.headlineSmall),
                    ],
                  ),
                  Text(
                    '${_steps.length} Tahapan',
                    style: TextStyle(color: colors.secondary, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ..._steps.asMap().entries.map((entry) {
                final idx = entry.key;
                final step = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${idx + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                      child: Text(step.title,
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: colors.onSurface))),
                                  IconButton(
                                    onPressed: () => _addStepDialog(step),
                                    tooltip: 'Edit langkah',
                                    icon: Icon(Icons.edit_outlined,
                                        size: 18,
                                        color: colors.onSurfaceVariant),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        setState(() => _steps.remove(step)),
                                    tooltip: 'Hapus langkah',
                                    icon: Icon(Icons.close,
                                        size: 18, color: colors.outline),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                step.description,
                                style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _addStepDialog(),
                icon: Icon(Icons.add_task,
                    color: colors.onSurfaceVariant, size: 18),
                label: Text(
                  'Tambah Langkah Baru',
                  style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 46),
                  side: BorderSide(color: colors.surfaceContainerHighest),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),

        ElevatedButton(
          onPressed: _isPublishing ? null : _handlePublish,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            elevation: 4,
          ),
          child: _isPublishing
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2.5),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.recipe == null
                          ? 'Terbitkan Resep Sekarang'
                          : 'Simpan Perubahan',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward, size: 18),
                  ],
                ),
        ),
        if (widget.recipe == null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _isPublishing ? null : _saveDraft,
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              backgroundColor: colors.surfaceContainerLowest,
              foregroundColor: colors.primary,
              side: BorderSide(color: colors.primary.withValues(alpha: 0.35)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: context.primaryBadgeBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _isPublishing
                      ? Padding(
                          padding: const EdgeInsets.all(11),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.primary,
                          ),
                        )
                      : Icon(Icons.save_outlined, color: context.primaryBadgeFg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Simpan sebagai draf',
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Satu draf per akun · Foto perlu dipilih ulang',
                        style: TextStyle(
                          color: colors.onSurfaceVariant,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: colors.secondary),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
      ],
    );
    return AbsorbPointer(absorbing: _isPublishing, child: form);
  }

  Widget _buildMetricInput(BuildContext context, String label, IconData icon,
      Color color, TextEditingController ctrl) {
    final colors = context.colors;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(color: colors.secondary, fontSize: 11)),
            TextField(
              controller: ctrl,
              textAlign: TextAlign.center,
              onChanged: (_) => setState(() {}),
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: colors.onSurface),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 4),
                filled: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
