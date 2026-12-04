import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color lightBackground = Color(0xFFFAF6F0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF2B2B2B);
  static const Color lightMuted = Color(0xFF6F675D);

  static const Color darkBackground = Color(0xFF1A1816);
  static const Color darkSurface = Color(0xFF26231F);
  static const Color darkText = Color(0xFFEDE8E0);
  static const Color darkMuted = Color(0xFFA39B90);

  static const Color accentLight = Color(0xFFF28C1B);
  static const Color accentDark = Color(0xFFFFA64D);
  static const Color charcoal = Color(0xFF2B2B2B);
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
}

class AppRadius {
  AppRadius._();

  static const double card = 20;
  static const double button = 14;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(isDark: false);

  static ThemeData dark() => _build(isDark: true);

  static ThemeData _build({required bool isDark}) {
    final Color background =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final Color surface =
        isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final Color text = isDark ? AppColors.darkText : AppColors.lightText;
    final Color muted = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final Color accent =
        isDark ? AppColors.accentDark : AppColors.accentLight;

    final ColorScheme scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: accent,
      onPrimary: AppColors.charcoal,
      secondary: accent,
      onSecondary: AppColors.charcoal,
      error: isDark ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E),
      onError: isDark ? const Color(0xFF601410) : Colors.white,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 22,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 2,
        indicatorColor: isDark
            ? const Color(0x4DFFA64D)
            : const Color(0x4DF28C1B),
      ),
    );
  }
}
