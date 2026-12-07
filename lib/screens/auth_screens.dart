import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  final ValueChanged<AppUser> onLoginSuccess;
  final VoidCallback onNavigateToRegister;
  final VoidCallback? onBackToGuest;
  final ToastCallback? onShowToast;

  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
    required this.onNavigateToRegister,
    this.onBackToGuest,
    this.onShowToast,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _showPassword = false;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_emailCtrl.text.trim().isEmpty) {
      widget.onShowToast?.call('Silakan masukkan email Anda.', error: true);
      return;
    }
    if (_passCtrl.text.isEmpty) {
      widget.onShowToast?.call('Silakan masukkan kata sandi.', error: true);
      return;
    }
    if (_loading) return;
    setState(() => _loading = true);

    final res = await AuthService.signInWithEmail(
      email: _emailCtrl.text.trim(),
      password: _passCtrl.text,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (res.ok && res.user != null) {
      widget.onLoginSuccess(res.user!);
    } else {
      widget.onShowToast?.call(
        res.message.isEmpty ? 'Login gagal. Coba lagi.' : res.message,
        error: true,
      );
    }
  }

  Future<void> _submitGoogle() async {
    if (_loading) return;
    setState(() => _loading = true);

    final res = await AuthService.signInWithGoogle();

    if (!mounted) return;
    setState(() => _loading = false);

    if (res.ok && res.user != null) {
      widget.onLoginSuccess(res.user!);
    } else {
      widget.onShowToast?.call(
        res.message.isEmpty ? 'Login Google gagal. Coba lagi.' : res.message,
        error: true,
      );
    }
  }

  Future<void> _forgotPassword() async {
    if (_loading) return;
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      widget.onShowToast?.call('Masukkan email yang valid terlebih dahulu.',
          error: true);
      return;
    }
    setState(() => _loading = true);
    final res = await AuthService.sendPasswordReset(email);
    if (!mounted) return;
    setState(() => _loading = false);
    widget.onShowToast?.call(
      res.message.isEmpty ? 'Gagal mengirim email pemulihan.' : res.message,
      error: !res.ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Back to Guest option
              if (widget.onBackToGuest != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _loading ? null : widget.onBackToGuest,
                    style:
                        TextButton.styleFrom(foregroundColor: colors.secondary),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text(
                      'Lanjut sebagai Tamu',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              const SizedBox(height: 8),

              // Logo Lockup
              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: context.primaryBadgeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.soup_kitchen,
                          color: context.primaryBadgeFg, size: 32),
                    ),
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.local_fire_department,
                            color: Colors.white, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Text(
                'Selamat Datang Kembali!',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Masuk untuk mengakses koleksi resep dan mulai memasak hidangan favoritmu.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.secondary, fontSize: 13),
              ),
              const SizedBox(height: 24),

              // Card
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 14),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Email',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: colors.onSurface)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.mail_outline,
                            size: 20, color: colors.secondary),
                        hintText: 'nama@email.com',
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text('Kata Sandi',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: colors.onSurface)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passCtrl,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline,
                            size: 20, color: colors.secondary),
                        hintText: 'Masukkan kata sandi',
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? 'Sembunyikan kata sandi'
                              : 'Lihat kata sandi',
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            size: 20,
                            color: colors.secondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : _forgotPassword,
                        child: Text('Lupa Sandi?',
                            style: TextStyle(
                                color: colors.primary, fontSize: 12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Masuk Sekarang',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward, size: 18),
                              ],
                            ),
                    ),
                    if (AuthService.isGoogleSignInSupported) ...[
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              'ATAU MASUK DENGAN',
                              style: TextStyle(
                                  color: colors.secondary,
                                  fontSize: 10,
                                  letterSpacing: 0.5),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : _submitGoogle,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.surfaceContainerLow,
                            side: BorderSide.none,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          icon: Icon(Icons.g_mobiledata,
                              size: 24, color: colors.onSurface),
                          label: Text('Lanjutkan dengan Google',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: colors.onSurface)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Belum punya akun?',
                      style: TextStyle(color: colors.secondary, fontSize: 13)),
                  TextButton(
                    onPressed: _loading ? null : widget.onNavigateToRegister,
                    style:
                        TextButton.styleFrom(foregroundColor: colors.primary),
                    child: const Text(
                      'Daftar Sekarang',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  final ValueChanged<AppUser> onRegisterSuccess;
  final VoidCallback onNavigateToLogin;
  final VoidCallback? onBackToGuest;
  final ToastCallback? onShowToast;

  const RegisterScreen({
    super.key,
    required this.onRegisterSuccess,
    required this.onNavigateToLogin,
    this.onBackToGuest,
    this.onShowToast,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  bool _showPassword = false;
  bool _showConfirm = false;
  bool _agree = true;
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_nameCtrl.text.trim().isEmpty) {
      widget.onShowToast?.call('Mohon masukkan nama lengkap Anda.', error: true);
      return;
    }
    if (_emailCtrl.text.trim().isEmpty || !_emailCtrl.text.contains('@')) {
      widget.onShowToast?.call('Mohon masukkan email yang valid.', error: true);
      return;
    }
    if (_passCtrl.text.length < 6) {
      widget.onShowToast?.call('Kata sandi minimal 6 karakter.', error: true);
      return;
    }
    if (_passCtrl.text != _confirmPassCtrl.text) {
      widget.onShowToast?.call('Konfirmasi kata sandi belum sesuai.', error: true);
      return;
    }
    if (!_agree) {
      widget.onShowToast?.call('Silakan setujui syarat & ketentuan.', error: true);
      return;
    }
    if (_loading) return;
    setState(() => _loading = true);

    final res = await AuthService.register(
      name: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      password: _passCtrl.text,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (res.ok && res.user != null) {
      widget.onRegisterSuccess(res.user!);
    } else {
      widget.onShowToast?.call(
        res.message.isEmpty ? 'Registrasi gagal. Coba lagi.' : res.message,
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Back to Guest option
              if (widget.onBackToGuest != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _loading ? null : widget.onBackToGuest,
                    style:
                        TextButton.styleFrom(foregroundColor: colors.secondary),
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text(
                      'Lanjut sebagai Tamu',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              const SizedBox(height: 8),

              Center(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: context.primaryBadgeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.soup_kitchen,
                          color: context.primaryBadgeFg, size: 32),
                    ),
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.star,
                            color: Colors.white, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Text(
                'Buat Akun Baru',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Daftar akun untuk mulai menyimpan favorit dan mengunggah resep kreasi Anda ke komunitas Resep Oma.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.secondary, fontSize: 13),
              ),
              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 14),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nama Lengkap',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: colors.onSurface)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameCtrl,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.person_outline,
                            size: 20, color: colors.secondary),
                        hintText: 'Misal: Budi Pratama',
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text('Email',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: colors.onSurface)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.mail_outline,
                            size: 20, color: colors.secondary),
                        hintText: 'nama@email.com',
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text('Kata Sandi',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: colors.onSurface)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _passCtrl,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline,
                            size: 20, color: colors.secondary),
                        hintText: 'Minimal 6 karakter',
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? 'Sembunyikan kata sandi'
                              : 'Lihat kata sandi',
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                          icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 20,
                              color: colors.secondary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text('Ulangi Kata Sandi',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: colors.onSurface)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _confirmPassCtrl,
                      obscureText: !_showConfirm,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.lock_outline,
                            size: 20, color: colors.secondary),
                        hintText: 'Ketik ulang kata sandi',
                        suffixIcon: IconButton(
                          tooltip: _showConfirm
                              ? 'Sembunyikan konfirmasi sandi'
                              : 'Lihat konfirmasi sandi',
                          onPressed: () =>
                              setState(() => _showConfirm = !_showConfirm),
                          icon: Icon(
                              _showConfirm
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              size: 20,
                              color: colors.secondary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: _agree,
                          activeColor: AppColors.primary,
                          onChanged: (val) =>
                              setState(() => _agree = val ?? true),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              'Saya menyetujui Syarat & Ketentuan serta Kebijakan Privasi',
                              style: TextStyle(
                                  fontSize: 12, color: colors.secondary),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Daftar Sekarang',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                SizedBox(width: 8),
                                Icon(Icons.arrow_forward, size: 18),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Sudah punya akun?',
                      style: TextStyle(color: colors.secondary, fontSize: 13)),
                  TextButton(
                    onPressed: _loading ? null : widget.onNavigateToLogin,
                    style:
                        TextButton.styleFrom(foregroundColor: colors.primary),
                    child: const Text(
                      'Masuk di sini',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
