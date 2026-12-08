import 'package:flutter/material.dart';
import '../models/recipe_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/recipe_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/page_header.dart';

class ProfilScreen extends StatefulWidget {
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onSelectRecipe;
  final ValueChanged<String> onDeleteRecipe;
  final VoidCallback onNavigateToUpload;
  final ValueChanged<Recipe> onEditRecipe;
  final VoidCallback onNavigateToFavorites;
  final VoidCallback onNavigateToAdmin;
  final VoidCallback onLogout;
  final VoidCallback onLogin;
  final bool isLoggedIn;
  final bool isAdmin;
  final String? userId;
  final String userName;
  final String userEmail;
  final String? userAvatar;
  final ToastCallback? onShowToast;
  final bool darkMode;
  final ValueChanged<bool>? onToggleDarkMode;
  final VoidCallback? onLoadMore;
  final bool loadingMore;

  /// (nama, email, profil Firestore hasil penyimpanan — null bila tamu)
  final void Function(String name, String email, AppUser? updatedUser)?
      onUpdateProfile;

  const ProfilScreen({
    super.key,
    required this.recipes,
    required this.onSelectRecipe,
    required this.onDeleteRecipe,
    required this.onNavigateToUpload,
    required this.onEditRecipe,
    required this.onNavigateToFavorites,
    required this.onNavigateToAdmin,
    required this.onLogout,
    required this.onLogin,
    this.isLoggedIn = false,
    this.isAdmin = false,
    this.userId,
    this.userName = 'Tamu',
    this.userEmail = 'guest@resepoma.id',
    this.userAvatar,
    this.onUpdateProfile,
    this.onShowToast,
    this.darkMode = false,
    this.onToggleDarkMode,
    this.onLoadMore,
    this.loadingMore = false,
  });

  @override
  State<ProfilScreen> createState() => _ProfilScreenState();
}

class _ProfilScreenState extends State<ProfilScreen> {
  late String _name;
  late String _email;
  bool _sortLatest = true;
  Future<(int, int)>? _followCounts;
  Future<Map<String, dynamic>?>? _draftFuture;
  Future<int?>? _recipeCount;
  late int _loadedRecipeCount;

  @override
  void initState() {
    super.initState();
    _name = widget.isLoggedIn ? widget.userName : 'Pengguna Tamu';
    _email = widget.isLoggedIn ? widget.userEmail : 'Belum masuk akun';
    _loadedRecipeCount = widget.recipes.length;
    if (widget.userId != null) {
      _followCounts = RecipeService.followCounts(widget.userId!);
      _draftFuture = RecipeService.fetchDraft(widget.userId!);
      _recipeCount = RecipeService.countOwnRecipes(widget.userId!);
    }
  }

  @override
  void didUpdateWidget(covariant ProfilScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId) {
      _followCounts = widget.userId == null
          ? null
          : RecipeService.followCounts(widget.userId!);
      _draftFuture = widget.userId == null
          ? null
          : RecipeService.fetchDraft(widget.userId!);
    }
    // Induk bisa menghapus resep langsung dari daftar yang sama.
    if (widget.userId != oldWidget.userId ||
        widget.recipes.length < _loadedRecipeCount) {
      _recipeCount = widget.userId == null
          ? null
          : RecipeService.countOwnRecipes(widget.userId!);
    }
    _loadedRecipeCount = widget.recipes.length;
    if (widget.isLoggedIn != oldWidget.isLoggedIn ||
        widget.userName != oldWidget.userName ||
        widget.userEmail != oldWidget.userEmail) {
      _name = widget.isLoggedIn ? widget.userName : 'Pengguna Tamu';
      _email = widget.isLoggedIn ? widget.userEmail : 'Belum masuk akun';
    }
  }

  Future<void> _changeAvatar() async {
    if (!widget.isLoggedIn || widget.userId == null) {
      widget.onShowToast?.call(
          'Masuk akun terlebih dahulu untuk mengubah foto profil.',
          error: true);
      return;
    }
    final file = await StorageService.pickImage();
    if (file == null || !mounted) return;
    final uid = widget.userId!;

    widget.onShowToast?.call('Mengunggah foto profil...');
    late final String url;
    try {
      url = await StorageService.uploadImage(
        file,
        bucket: 'avatars',
        uid: uid,
      );
    } on ImageUploadException catch (e) {
      if (mounted) widget.onShowToast?.call(e.message, error: true);
      return;
    }

    if (!mounted) return;
    if (uid != widget.userId || uid != AuthService.firebaseUser?.uid) {
      widget.onShowToast?.call(
          'Akun berubah saat upload. Foto tidak dipasang; hapus file lama secara manual.',
          error: true);
      return;
    }
    final res = await AuthService.updateProfile(avatar: url);
    if (!mounted || uid != widget.userId || uid != AuthService.firebaseUser?.uid) {
      return;
    }
    if (!res.ok || res.user == null) {
      widget.onShowToast?.call(
        'Foto sudah terunggah ke Supabase, tetapi profil gagal disimpan ke Firestore. '
        'File tetap tersimpan dan tidak dihapus. ${res.message}',
        error: true,
      );
      return;
    }
    widget.onUpdateProfile?.call(res.user!.name, res.user!.email, res.user);
    widget.onShowToast?.call(res.message.contains('resep lama')
        ? res.message : 'Foto profil berhasil diperbarui.');
  }

  void _editProfileDialog() {
    var name = _name;
    var email = _email;
    bool saving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Profil', style: TextStyle(fontSize: 16)),
          content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                  initialValue: _name,
                  onChanged: (value) => name = value,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap')),
              const SizedBox(height: 10),
              TextFormField(
                  initialValue: _email,
                  onChanged: (value) => email = value,
                  decoration: const InputDecoration(labelText: 'Email')),
              if (widget.isLoggedIn)
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _changePasswordDialog();
                  },
                  child: const Text('Ubah Kata Sandi'),
                ),
            ],
          )),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      final newName = name.trim().isEmpty ? _name : name.trim();
                      final newEmail =
                          email.trim().isEmpty ? _email : email.trim();

                       AppUser? savedUser;
                       String? savedMessage;

                       // Simpan ke Firestore (jika user sudah login)
                       if (widget.isLoggedIn && widget.userId != null) {
                         final uid = widget.userId;
                         setDialogState(() => saving = true);
                         final res = await AuthService.updateProfile(
                           name: newName,
                           email: newEmail,
                         );
                         if (!mounted || !context.mounted ||
                             uid != widget.userId ||
                             uid != AuthService.firebaseUser?.uid) {
                           return;
                         }
                        if (!res.ok) {
                          setDialogState(() => saving = false);
                          widget.onShowToast?.call(
                            res.message.isEmpty
                                ? 'Gagal menyimpan profil.'
                                : res.message,
                            error: true,
                          );
                          return;
                        }
                         savedUser = res.user;
                         savedMessage = res.message;
                      }

                       setState(() {
                         _name = savedUser?.name ?? newName;
                         _email = savedUser?.email ?? newEmail;
                       });
                       if (context.mounted) Navigator.pop(context);
                       widget.onUpdateProfile
                           ?.call(_name, _email, savedUser);
                       widget.onShowToast?.call(
                         widget.isLoggedIn
                             ? savedMessage ?? 'Profil berhasil disimpan ke database!'
                            : 'Nama berhasil diubah menjadi "$newName" (mode tamu, tidak tersimpan).',
                      );
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changePasswordDialog() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Ubah Kata Sandi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: oldCtrl, obscureText: true,
                    decoration: const InputDecoration(labelText: 'Kata sandi lama')),
                TextField(controller: newCtrl, obscureText: true,
                    decoration: const InputDecoration(labelText: 'Kata sandi baru')),
                TextField(controller: confirmCtrl, obscureText: true,
                    decoration: const InputDecoration(labelText: 'Konfirmasi kata sandi baru')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: saving ? null : () async {
                if (newCtrl.text != confirmCtrl.text) {
                  widget.onShowToast?.call('Konfirmasi kata sandi baru tidak sesuai.', error: true);
                  return;
                }
                setDialogState(() => saving = true);
                final res = await AuthService.changePassword(
                  oldPassword: oldCtrl.text, newPassword: newCtrl.text,
                );
                if (!dialogContext.mounted) return;
                setDialogState(() => saving = false);
                widget.onShowToast?.call(res.message, error: !res.ok);
                if (res.ok) Navigator.pop(dialogContext);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    oldCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final myRecipes = widget.isLoggedIn
        ? widget.recipes.where((r) => r.isMyRecipe).toList()
        : <Recipe>[];

    if (!_sortLatest) {
      myRecipes.sort((a, b) => b.likesCount.compareTo(a.likesCount));
    }

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header halaman: judul + notifikasi + avatar.
        // Avatar header tidak mengganti foto: ganti foto hanya dari avatar besar
        // di bawah, agar tap tak sengaja tidak membuka galeri/kamera.
        PageHeader(
          title: 'Profil',
          userId: widget.userId,
          avatarUrl: widget.userAvatar,
        ),
        const SizedBox(height: 16),

        // Profile Header
        Row(
          children: [
            if (widget.isLoggedIn)
              Tooltip(
                message: 'Ubah foto profil',
                child: GestureDetector(
                  onTap: _changeAvatar,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      widget.userAvatar?.isNotEmpty == true
                          ? AppCachedImage(
                              imageUrl: widget.userAvatar!,
                              width: 72,
                              height: 72,
                              isCircle: true)
                          : CircleAvatar(
                              radius: 36,
                              backgroundColor: colors.surfaceContainerHigh,
                              child: Icon(Icons.person_outline,
                                  size: 36, color: colors.secondary)),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.surface, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt,
                              color: Colors.white, size: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person_outline,
                    size: 36, color: colors.secondary),
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineMedium),
                  Text(_email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: colors.onSurfaceVariant, fontSize: 13)),
                ],
              ),
            ),
            if (widget.isAdmin)
              IconButton(
                tooltip: 'Buka panel admin',
                onPressed: widget.onNavigateToAdmin,
                icon: Icon(Icons.settings, color: colors.onSurface),
                style: IconButton.styleFrom(
                    backgroundColor: colors.surfaceContainer),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // Action Button: Edit Profil (if logged in) or Masuk / Daftar Akun (if guest)
        if (widget.isLoggedIn)
          OutlinedButton.icon(
            onPressed: _editProfileDialog,
            icon: Icon(Icons.edit, size: 16, color: colors.onSurface),
            label: Text('Edit Profil',
                style: TextStyle(
                    color: colors.onSurface, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.surfaceContainerHigh,
              side: BorderSide.none,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
          )
        else
          ElevatedButton.icon(
            onPressed: widget.onLogin,
            icon: const Icon(Icons.login, size: 18),
            label: const Text('Masuk / Daftar'),
          ),
        if (widget.isLoggedIn &&
            widget.userId != null &&
            AuthService.firebaseUser?.emailVerified == false) ...[
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              title: const Text('Email belum terverifikasi'),
              subtitle: Text(widget.userEmail),
              trailing: TextButton(
                  onPressed: () async {
                    final result = await AuthService.sendVerificationEmail();
                    widget.onShowToast?.call(result.message, error: !result.ok);
                    if (mounted) setState(() {});
                  },
                  child: const Text('Kirim tautan')),
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Stats Box
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03), blurRadius: 10),
            ],
          ),
          child: Column(
            children: [
              FutureBuilder<int?>(
                future: _recipeCount,
                builder: (context, snapshot) {
                  final count = snapshot.connectionState == ConnectionState.done
                      ? snapshot.data
                      : null;
                  return Text(
                    widget.isLoggedIn ? count?.toString() ?? '—' : '0',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: colors.onSurface,
                    ),
                  );
                },
              ),
              Text('Resep Saya',
                  style:
                      TextStyle(color: colors.onSurfaceVariant, fontSize: 12)),
              if (widget.isLoggedIn)
                Text(
                    '${myRecipes.fold<int>(0, (total, recipe) => total + recipe.likesCount)} '
                    'suka dari resep yang dimuat',
                    style:
                        TextStyle(color: colors.onSurfaceVariant, fontSize: 12)),
            ],
          ),
        ),
        if (widget.isLoggedIn && widget.userId != null && RecipeService.isReady)
          FutureBuilder<(int, int)>(
            future: _followCounts,
            builder: (context, snap) => snap.hasData
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                        '${snap.data!.$1} pengikut • ${snap.data!.$2} mengikuti',
                        textAlign: TextAlign.center))
                : const SizedBox.shrink(),
          ),
        if (widget.isLoggedIn && widget.userId != null && RecipeService.isReady)
          FutureBuilder<Map<String, dynamic>?>(
            future: _draftFuture,
            builder: (context, snap) => snap.hasData && snap.data != null
                ? Card(
                    child: ListTile(
                      title: Text('Draf: ${snap.data!['title']}'),
                      subtitle:
                          const Text('Foto perlu dipilih ulang sebelum terbit.'),
                      onTap: widget.onNavigateToUpload,
                      trailing: IconButton(
                        tooltip: 'Hapus draf',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final expectedVersion =
                              RecipeService.draftVersion(snap.data!);
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              title: const Text('Hapus draf?'),
                              content: const Text(
                                  'Teks draf yang tersimpan akan hilang permanen.'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialog, false),
                                    child: const Text('Batal')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialog, true),
                                    child: const Text('Hapus')),
                              ],
                            ),
                          );
                          if (confirmed != true || !mounted) return;
                          final result = await RecipeService.deleteDraft(
                            widget.userId!,
                            expectedVersion: expectedVersion,
                          );
                          if (!mounted) return;
                          widget.onShowToast?.call(result.message, error: !result.ok);
                          setState(() {
                            _draftFuture =
                                RecipeService.fetchDraft(widget.userId!);
                          });
                        },
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        const SizedBox(height: 18),

        // Buat Resep Promo Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primaryContainer, AppColors.primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.3),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.soup_kitchen,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Punya kreasi baru hari ini?',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13),
                    ),
                    Text(
                      'Unggah foto & langkah memasakmu',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: widget.onNavigateToUpload,
                icon: const Icon(Icons.add, size: 16, color: AppColors.primary),
                label: const Text(
                  'Buat Resep',
                  style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Active Recipes Section Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text('Resep Publik',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: colors.onSurface)),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: context.primaryBadgeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${myRecipes.length}',
                    style: TextStyle(
                        color: context.primaryBadgeFg,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (widget.isLoggedIn)
              InkWell(
                onTap: () => setState(() => _sortLatest = !_sortLatest),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      Text(_sortLatest ? 'Terbaru' : 'Terpopuler',
                          style: TextStyle(
                              fontSize: 12, color: colors.onSurfaceVariant)),
                      Icon(Icons.expand_more,
                          size: 16, color: colors.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );

    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.isLoggedIn || myRecipes.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                widget.isLoggedIn
                    ? 'Anda belum memiliki resep yang diunggah.'
                    : 'Masuk akun untuk melihat dan mengelola resep kreasi Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.secondary, fontSize: 12),
              ),
            ),
          ),
        if (widget.isLoggedIn && widget.onLoadMore != null) ...[
          const SizedBox(height: 8),
          Center(
            child: OutlinedButton(
              onPressed: widget.loadingMore ? null : widget.onLoadMore,
              child: Text(
                  widget.loadingMore ? 'Memuat...' : 'Muat lebih banyak resep'),
            ),
          ),
        ],
        const SizedBox(height: 24),

        // Account Settings List
        Text(
          'PENGATURAN AKUN',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),

        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03), blurRadius: 10),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Material(
              color: colors.surfaceContainerLowest,
              child: Column(
                children: [
                  _buildSettingTile(
                    icon: Icons.bookmark,
                    label: 'Resep Favorit',
                    onTap: widget.onNavigateToFavorites,
                  ),
                  if (widget.isAdmin) ...[
                    const Divider(height: 1, indent: 56),
                    _buildSettingTile(
                      icon: Icons.manage_accounts,
                      label: 'Pengaturan Akun & Panel Admin',
                      onTap: widget.onNavigateToAdmin,
                    ),
                  ],
                  const Divider(height: 1, indent: 56),
                  if (widget.onToggleDarkMode != null) ...[
                    SwitchListTile(
                      title: const Text('Mode Gelap'),
                      secondary: _settingIcon(
                          Icons.dark_mode_outlined, colors.onSurfaceVariant),
                      value: widget.darkMode,
                      onChanged: widget.onToggleDarkMode,
                    ),
                    const Divider(height: 1, indent: 56),
                  ],
                  if (widget.isLoggedIn)
                    _buildSettingTile(
                      icon: Icons.logout,
                      label: 'Keluar',
                      color: colors.primary,
                      onTap: widget.onLogout,
                    )
                  else
                    _buildSettingTile(
                      icon: Icons.login,
                      label: 'Masuk / Registrasi Akun',
                      color: colors.primary,
                      onTap: widget.onLogin,
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: myRecipes.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) return header;
        if (index <= myRecipes.length) {
          return _buildMyRecipeCard(context, myRecipes[index - 1]);
        }
        return footer;
      },
    );
  }

  Widget _buildMyRecipeCard(BuildContext context, Recipe recipe) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03), blurRadius: 8),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => widget.onSelectRecipe(recipe),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                AppCachedImage(
                  imageUrl: recipe.image,
                  width: 60,
                  height: 60,
                  isCircle: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                recipe.category,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 10,
                                    color: colors.onSurfaceVariant),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '• ${recipe.publishedAgo}',
                            style:
                                TextStyle(color: colors.secondary, fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: colors.onSurface),
                      ),
                      Text(
                        recipe.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: colors.onSurfaceVariant, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => widget.onEditRecipe(recipe),
                  tooltip: 'Edit resep',
                  icon: Icon(Icons.edit,
                      size: 18, color: colors.onSurfaceVariant),
                ),
                IconButton(
                  tooltip: 'Hapus resep',
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialog) => AlertDialog(
                        title: const Text('Hapus resep?'),
                        content: Text(
                            '"${recipe.title}" akan dihapus permanen. Foto yang sudah diunggah tetap tersimpan.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(dialog, false),
                              child: const Text('Batal')),
                          TextButton(
                              onPressed: () => Navigator.pop(dialog, true),
                              child: const Text('Hapus')),
                        ],
                      ),
                    );
                    if (confirmed == true) widget.onDeleteRecipe(recipe.id);
                  },
                  icon: Icon(Icons.delete_outline,
                      size: 18, color: colors.error),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Lingkaran ikon yang sama untuk semua baris setelan (termasuk Mode Gelap),
  /// supaya ikon sejajar rapi satu kolom.
  Widget _settingIcon(IconData icon, Color fg) => CircleAvatar(
        radius: 18,
        backgroundColor: fg.withValues(alpha: 0.12),
        child: Icon(icon, color: fg, size: 18),
      );

  Widget _buildSettingTile({
    required IconData icon,
    required String label,
    Color? color,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    final fg = color ?? colors.onSurfaceVariant;
    return ListTile(
      onTap: onTap,
      leading: _settingIcon(icon, fg),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: color ?? colors.onSurface,
        ),
      ),
      trailing: Icon(Icons.chevron_right,
          size: 20, color: colors.onSurfaceVariant),
    );
  }
}
