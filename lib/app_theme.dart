import 'package:flutter/material.dart';

class AppColors {
  // Brand accent
  static const Color primary = Color(0xFF2B7FFF);
  static const Color primaryLight = Color(0xFF60B5FF);
  static const Color primaryDark = Color(0xFF1A5FD6);
  static const Color accentAmber = Color(0xFFFF9F2E);

  // Recall semantic colors
  static const Color know = Color(0xFF10B981);
  static const Color vague = Color(0xFFF59E0B);
  static const Color forget = Color(0xFFEF4444);

  // Light surfaces
  static const Color lightBg = Color(0xFFEEF5FF);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightSubText = Color(0xFF52627A);

  // Dark surfaces (eye-care deep slate blue, not pure black)
  static const Color darkBg = Color(0xFF0B1220);
  static const Color darkText = Color(0xFFF1F5F9);
  static const Color darkSubText = Color(0xFF94A3B8);
}

class AppTheme {
  static const String? fontSans = null; // Use native OS font (MiSans / HarmonyOS Sans / Roboto) to save 3.4MB
  static const String fontPhonetic = 'DejaVuSans';

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontSans,
      scaffoldBackgroundColor: AppColors.lightBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
        primary: AppColors.primary,
        secondary: AppColors.accentAmber,
        surface: Colors.white,
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.lightText,
        displayColor: AppColors.lightText,
        fontFamily: fontSans,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.lightText,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xE60F172A),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontFamily: fontSans,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontSans,
      scaffoldBackgroundColor: AppColors.darkBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryLight,
        brightness: Brightness.dark,
        primary: AppColors.primaryLight,
        secondary: AppColors.accentAmber,
        surface: const Color(0xFF132035),
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.darkText,
        displayColor: AppColors.darkText,
        fontFamily: fontSans,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.darkText,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xE61E293B),
        contentTextStyle: const TextStyle(
          color: AppColors.darkText,
          fontFamily: fontSans,
          fontSize: 13.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  static TextStyle phoneticStyle(BuildContext context, {double fontSize = 15}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextStyle(
      fontFamily: fontPhonetic,
      fontSize: fontSize,
      color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF475569),
      letterSpacing: 0.2,
    );
  }
}
