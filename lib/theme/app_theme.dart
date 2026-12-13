import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Primary Palette
  static const Color primary = Color(0xFFB60E3D);
  static const Color primaryContainer = Color(0xFFDA3054);
  static const Color primaryFixed = Color(0xFFFFDADB);
  static const Color primaryFixedDim = Color(0xFFFFB2B8);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFFFFFFFF);

  // Surface & Neutrals (Light)
  static const Color surface = Color(0xFFFAF9FD);
  static const Color surfaceBright = Color(0xFFFAF9FD);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF5F3F7);
  static const Color surfaceContainer = Color(0xFFEFEDF1);
  static const Color surfaceContainerHigh = Color(0xFFE9E7EC);
  static const Color surfaceContainerHighest = Color(0xFFE3E2E6);

  // Dark Slate & Accents
  static const Color inverseSurface = Color(0xFF2F3034);
  static const Color inverseOnSurface = Color(0xFFF2F0F4);

  // Text & Semantic
  static const Color onSurface = Color(0xFF1B1B1F);
  static const Color onSurfaceVariant = Color(0xFF5A4042);
  static const Color secondary = Color(0xFF5E5E65);
  static const Color secondaryContainer = Color(0xFFE4E1EA);
  static const Color tertiary = Color(0xFF8B4C11);
  static const Color tertiaryContainer = Color(0xFFA96428);
  static const Color outline = Color(0xFF8E6F71);
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  // Dark Theme Surfaces
  static const Color darkSurface = Color(0xFF121316);
  static const Color darkSurfaceContainerLowest = Color(0xFF1B1C20);
  static const Color darkSurfaceContainerLow = Color(0xFF202126);
  static const Color darkSurfaceContainer = Color(0xFF26272D);
  static const Color darkSurfaceContainerHigh = Color(0xFF2F3037);
  static const Color darkSurfaceContainerHighest = Color(0xFF3A3B44);
  static const Color darkOnSurface = Color(0xFFF2F0F4);
  static const Color darkOnSurfaceVariant = Color(0xFFC8C5CD);
  static const Color darkSecondary = Color(0xFFA6A3AF);
  static const Color darkOutline = Color(0xFF8E8A96);
  static const Color darkError = Color(0xFFFFB4AB);
  static const Color darkOnError = Color(0xFF690005);
  static const Color darkErrorContainer = Color(0xFF6E1418);
  static const Color darkOnErrorContainer = Color(0xFFFFDAD6);
}

extension AppThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;

  /// Warna turunan tema; ikut diinterpolasi saat mode gelap berganti.
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  /// Warna kartu gelap bergaya piring (platter) yang tetap terpisah jelas di mode gelap.
  Color get platterSurface => palette.platterSurface;

  /// Latar & warna aksen untuk badge/chip bernuansa primary yang ramah mode gelap.
  Color get primaryBadgeBg => palette.primaryBadgeBg;
  Color get primaryBadgeFg => palette.primaryBadgeFg;

  /// Warna chip aktif (pill gelap pada light mode, primary kontras pada dark mode).
  Color get activeChipBg => palette.activeChipBg;

  /// Durasi animasi ringan. Nol bila pengguna mematikan animasi di setelan OS.
  Duration get motionFast =>
      MediaQuery.of(this).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 160);
  Duration get motionSlow =>
      MediaQuery.of(this).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 240);
}

/// Warna turunan tema di luar [ColorScheme] yang perlu ikut halus saat mode
/// gelap diganti. Sebagai [ThemeExtension], [AnimatedTheme] me-lerp nilainya.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.platterSurface,
    required this.primaryBadgeBg,
    required this.primaryBadgeFg,
    required this.activeChipBg,
  });

  final Color platterSurface;
  final Color primaryBadgeBg;
  final Color primaryBadgeFg;
  final Color activeChipBg;

  static const light = AppPalette(
    platterSurface: AppColors.inverseSurface,
    primaryBadgeBg: AppColors.primaryFixed,
    primaryBadgeFg: AppColors.primary,
    activeChipBg: AppColors.inverseSurface,
  );

  static final dark = AppPalette(
    platterSurface: AppColors.darkSurfaceContainer,
    primaryBadgeBg: AppColors.primary.withValues(alpha: 0.25),
    primaryBadgeFg: AppColors.primaryFixedDim,
    activeChipBg: AppColors.primaryContainer,
  );

  @override
  AppPalette copyWith({
    Color? platterSurface,
    Color? primaryBadgeBg,
    Color? primaryBadgeFg,
    Color? activeChipBg,
  }) =>
      AppPalette(
        platterSurface: platterSurface ?? this.platterSurface,
        primaryBadgeBg: primaryBadgeBg ?? this.primaryBadgeBg,
        primaryBadgeFg: primaryBadgeFg ?? this.primaryBadgeFg,
        activeChipBg: activeChipBg ?? this.activeChipBg,
      );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) => other == null
      ? this
      : AppPalette(
          platterSurface:
              Color.lerp(platterSurface, other.platterSurface, t) ??
                  platterSurface,
          primaryBadgeBg:
              Color.lerp(primaryBadgeBg, other.primaryBadgeBg, t) ??
                  primaryBadgeBg,
          primaryBadgeFg:
              Color.lerp(primaryBadgeFg, other.primaryBadgeFg, t) ??
                  primaryBadgeFg,
          activeChipBg:
              Color.lerp(activeChipBg, other.activeChipBg, t) ?? activeChipBg,
        );
}

/// Toast dengan tingkat keparahan: `error` memilih ikon dan warna peringatan
/// alih-alih centang sukses.
typedef ToastCallback = void Function(String message, {bool error});

class AppTheme {
  static ThemeData lightTheme() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.surface,
      extensions: const [AppPalette.light],
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        primaryContainer: AppColors.primaryContainer,
        onPrimaryContainer: AppColors.onPrimaryContainer,
        secondary: AppColors.secondary,
        onSecondary: Colors.white,
        secondaryContainer: AppColors.secondaryContainer,
        onSecondaryContainer: AppColors.onSurface,
        surface: AppColors.surface,
        surfaceContainerLowest: AppColors.surfaceContainerLowest,
        surfaceContainerLow: AppColors.surfaceContainerLow,
        surfaceContainer: AppColors.surfaceContainer,
        surfaceContainerHigh: AppColors.surfaceContainerHigh,
        surfaceContainerHighest: AppColors.surfaceContainerHighest,
        onSurface: AppColors.onSurface,
        onSurfaceVariant: AppColors.onSurfaceVariant,
        inverseSurface: AppColors.inverseSurface,
        onInverseSurface: AppColors.inverseOnSurface,
        outline: AppColors.outline,
        error: AppColors.error,
        onError: Colors.white,
        errorContainer: AppColors.errorContainer,
        onErrorContainer: AppColors.onErrorContainer,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.plusJakartaSans(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: AppColors.onSurface,
          letterSpacing: -0.5,
        ),
        headlineLarge: GoogleFonts.plusJakartaSans(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: AppColors.onSurface,
          letterSpacing: -0.3,
        ),
        headlineMedium: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.onSurface,
        ),
        headlineSmall: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.onSurface,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: AppColors.onSurface,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.onSurfaceVariant,
        ),
        bodySmall: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.secondary,
        ),
        labelLarge: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.onSurface,
        ),
        labelMedium: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceContainerLowest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  static ThemeData darkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.darkSurface,
      extensions: [AppPalette.dark],
      colorScheme: const ColorScheme(
        brightness: Brightness.dark,
        primary: AppColors.primaryContainer,
        onPrimary: Colors.white,
        primaryContainer: AppColors.primary,
        onPrimaryContainer: Colors.white,
        secondary: AppColors.darkSecondary,
        onSecondary: AppColors.darkSurface,
        secondaryContainer: AppColors.darkSurfaceContainerHigh,
        onSecondaryContainer: AppColors.darkOnSurface,
        surface: AppColors.darkSurface,
        surfaceContainerLowest: AppColors.darkSurfaceContainerLowest,
        surfaceContainerLow: AppColors.darkSurfaceContainerLow,
        surfaceContainer: AppColors.darkSurfaceContainer,
        surfaceContainerHigh: AppColors.darkSurfaceContainerHigh,
        surfaceContainerHighest: AppColors.darkSurfaceContainerHighest,
        onSurface: AppColors.darkOnSurface,
        onSurfaceVariant: AppColors.darkOnSurfaceVariant,
        inverseSurface: AppColors.darkSurfaceContainerHigh,
        onInverseSurface: AppColors.darkOnSurface,
        outline: AppColors.darkOutline,
        error: AppColors.darkError,
        onError: AppColors.darkOnError,
        errorContainer: AppColors.darkErrorContainer,
        onErrorContainer: AppColors.darkOnErrorContainer,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).copyWith(
        displayLarge: GoogleFonts.plusJakartaSans(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          color: AppColors.darkOnSurface,
          letterSpacing: -0.5,
        ),
        headlineLarge: GoogleFonts.plusJakartaSans(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: AppColors.darkOnSurface,
        ),
        headlineMedium: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.darkOnSurface,
        ),
        headlineSmall: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.darkOnSurface,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: AppColors.darkOnSurface,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.darkOnSurfaceVariant,
        ),
        bodySmall: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.darkSecondary,
        ),
        labelLarge: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.darkOnSurface,
        ),
        labelMedium: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.darkOnSurfaceVariant,
        ),
        labelSmall: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.darkSecondary,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurfaceContainerLowest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkSurfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceContainerLow,
        hintStyle: const TextStyle(color: AppColors.darkSecondary),
        labelStyle: const TextStyle(color: AppColors.darkOnSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
