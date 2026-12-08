import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/main_navigation_screen.dart';
import 'services/firebase_service.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

const _darkModeKey = 'darkMode';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Aplikasi tetap jalan bila Firebase belum dikonfigurasi (mode offline).
  await FirebaseService.init();
  await SupabaseService.init();
  final prefs = await SharedPreferences.getInstance();
  runApp(DapurKitaApp(
    initialDarkMode: prefs.getBool(_darkModeKey) ?? false,
  ));
}

class DapurKitaApp extends StatefulWidget {
  const DapurKitaApp({super.key, this.initialDarkMode = false});

  final bool initialDarkMode;

  @override
  State<DapurKitaApp> createState() => _DapurKitaAppState();
}

class _DapurKitaAppState extends State<DapurKitaApp> {
  late bool _darkMode = widget.initialDarkMode;

  /// Bingkai layar terakhir sebelum tema berganti.
  ///
  /// Tema diganti seketika (satu frame), lalu bingkai lama dipudarkan di atas
  /// UI baru. Lebih murah daripada me-lerp ThemeData: tidak ada widget yang
  /// dibangun ulang per frame, hanya satu layer gambar dengan opacity — dan
  /// itulah yang membuat transisinya tidak tersendat di perangkat lambat.
  final GlobalKey _frameKey = GlobalKey();
  ui.Image? _oldFrame;
  int _fadeToken = 0;

  void _toggleDarkMode(bool value) {
    if (value == _darkMode) return;
    final previous = _oldFrame;
    final frame = _captureFrame();
    setState(() {
      _oldFrame = frame;
      _fadeToken++;
      _darkMode = value;
    });
    _disposeAfterFrame(previous);
    // Preferensi tampilan per perangkat; kegagalan simpan tidak menghalangi UI.
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool(_darkModeKey, value))
        .catchError((_) => false);
  }

  /// Salinan bingkai layar saat ini, atau null bila animasi dimatikan OS.
  ui.Image? _captureFrame() {
    if (WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      return null;
    }
    final boundary = _frameKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;
    try {
      return boundary.toImageSync(
        pixelRatio: WidgetsBinding
            .instance.platformDispatcher.views.first.devicePixelRatio,
      );
    } catch (_) {
      // Readback gagal: ganti tema tanpa cross-fade, jangan sampai crash.
      return null;
    }
  }

  void _clearOldFrame(int token) {
    // Tunggu bingkai berikutnya: gambar masih dipakai frame yang sedang dicat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _fadeToken) return;
      final frame = _oldFrame;
      setState(() => _oldFrame = null);
      _disposeAfterFrame(frame);
    });
  }

  void _disposeAfterFrame(ui.Image? image) {
    if (image == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => image.dispose());
  }

  @override
  void dispose() {
    _oldFrame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
        },
      ),
      title: 'Resep Oma — Komunitas Resep & Kuliner',
      debugShowCheckedModeBanner: false,
      themeMode: _darkMode ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      // Tema berganti seketika; kehalusan transisi ditangani overlay di bawah.
      themeAnimationDuration: Duration.zero,
      builder: (context, child) {
        final frame = _oldFrame;
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(key: _frameKey, child: child!),
            if (frame != null)
              IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_fadeToken),
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeInOut,
                  onEnd: () => _clearOldFrame(_fadeToken),
                  builder: (context, opacity, _) => Opacity(
                    opacity: opacity,
                    child: RawImage(image: frame, fit: BoxFit.fill),
                  ),
                ),
              ),
          ],
        );
      },
      home: MainNavigationScreen(
        darkMode: _darkMode,
        onToggleDarkMode: _toggleDarkMode,
      ),
    );
  }
}
