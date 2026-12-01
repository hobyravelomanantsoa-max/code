import 'package:flutter/material.dart';

/// Couleurs du thème sombre « nuit violette » (voir le prototype).
class AppColors {
  static const bg = Color(0xFF110D1F);
  static const surface2 = Color(0xFF19152C);
  static const line = Color(0xFF2B2546);
  static const ink = Color(0xFFF4F2FB);
  static const muted = Color(0xFFA39CBF);
  static const accent = Color(0xFFB794FB);
  static const a1 = Color(0xFF7C3AED);
  static const a2 = Color(0xFFA855F7);
  static const warn = Color(0xFFFF8A80);
  static const ok = Color(0xFF4ADE80);

  static const groupColors = {
    'Cloud': Color(0xFF60A5FA),
    'Banque': Color(0xFF34D399),
    'Dev': Color(0xFFA78BFA),
    'Messagerie': Color(0xFFFB923C),
  };
  static Color group(String g) => groupColors[g] ?? const Color(0xFF8B8FA3);
}

ThemeData buildAppTheme() {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppColors.line),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.a2,
      secondary: AppColors.accent,
      surface: AppColors.bg,
      onSurface: AppColors.ink,
      error: AppColors.warn,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      hintStyle: const TextStyle(color: AppColors.muted),
      prefixIconColor: AppColors.muted,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: AppColors.a2, width: 1.5)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface2,
      selectedColor: AppColors.line,
      showCheckmark: false,
      side: BorderSide.none,
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
