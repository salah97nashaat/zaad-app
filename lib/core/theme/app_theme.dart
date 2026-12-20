import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ZadColors {
  static const Color primary = Color(0xFF0F6B4E);
  static const Color primaryDark = Color(0xFF094A35);
  static const Color primaryLight = Color(0xFFE6F4EE);
  static const Color accent = Color(0xFFE89B2D);
  static const Color accentLight = Color(0xFFFFF4E2);
  static const Color background = Color(0xFFF8F7F4);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE7E4DC);
  static const Color textPrimary = Color(0xFF1A2320);
  static const Color textSecondary = Color(0xFF5F6E68);
  static const Color success = Color(0xFF1E8E5A);
  static const Color danger = Color(0xFFD64545);
  static const Color dangerLight = Color(0xFFFDECEC);
  static const Color info = Color(0xFF2563EB);
}

class ZadTheme {
  static ThemeData buildTheme() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ZadColors.primary,
        primary: ZadColors.primary,
        secondary: ZadColors.accent,
        surface: ZadColors.surface,
        error: ZadColors.danger,
      ),
      scaffoldBackgroundColor: ZadColors.background,
    );

    final textTheme = GoogleFonts.cairoTextTheme(base.textTheme).apply(
      bodyColor: ZadColors.textPrimary,
      displayColor: ZadColors.textPrimary,
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: ZadColors.surface,
        foregroundColor: ZadColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: ZadColors.textPrimary,
          fontSize: 19,
        ),
      ),
      cardTheme: CardThemeData(
        color: ZadColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: ZadColors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ZadColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ZadColors.primary,
          side: const BorderSide(color: ZadColors.primary, width: 1.4),
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ZadColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ZadColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ZadColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: ZadColors.primary, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: ZadColors.surface,
        indicatorColor: ZadColors.primaryLight,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            fontSize: 10,
            height: 1.15,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? ZadColors.primary : ZadColors.textSecondary,
          );
        }),
      ),
    );
  }
}
