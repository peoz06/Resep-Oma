import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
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

  void _toggleDarkMode(bool value) {
    setState(() {
      _darkMode = value;
    });
    // Preferensi tampilan per perangkat; kegagalan simpan tidak menghalangi UI.
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setBool(_darkModeKey, value))
        .catchError((_) => false);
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
      // MaterialApp sendiri mem-fade ThemeData; atur durasi/kurvanya saja.
      themeAnimationDuration: const Duration(milliseconds: 300),
      themeAnimationCurve: Curves.easeInOut,
      home: MainNavigationScreen(
        darkMode: _darkMode,
        onToggleDarkMode: _toggleDarkMode,
      ),
    );
  }
}
