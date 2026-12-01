import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import '../../core/config/prefs.dart';

/// Couleurs de l'interface, recalculées à chaque changement de paramètres
/// (thème, couleur d'accent, fond, couleurs des groupes, taille des codes).
class AppColors {
  static Brightness brightness = Brightness.dark;
  static Color bg = const Color(0xFF110D1F);
  static Color surface2 = const Color(0xFF19152C);
  static Color line = const Color(0xFF2B2546);
  static Color ink = const Color(0xFFF4F2FB);
  static Color muted = const Color(0xFFA39CBF);
  static Color accent = const Color(0xFFB794FB);
  static Color a1 = const Color(0xFF7C3AED);
  static Color a2 = const Color(0xFFA855F7);
  static Color warn = const Color(0xFFFF8A80);
  static Color ok = const Color(0xFF4ADE80);
  static Color glow = const Color(0xFF2B1858);
  static double codeSize = 26;
  static Map<String, String> _groupColors = Map.of(defaultGroupColors);

  /// Préréglages : dégradé (a1, a2), accent en thème clair, accent en thème sombre.
  static const accentPresets = <String, List<Color>>{
    'violet': [Color(0xFF7C3AED), Color(0xFFA855F7), Color(0xFF6D28D9), Color(0xFFB794FB)],
    'bleu': [Color(0xFF2563EB), Color(0xFF3B82F6), Color(0xFF1D4ED8), Color(0xFF93C5FD)],
    'vert': [Color(0xFF047857), Color(0xFF10B981), Color(0xFF047857), Color(0xFF6EE7B7)],
    'orange': [Color(0xFFC2410C), Color(0xFFF59E0B), Color(0xFFC2410C), Color(0xFFFDBA74)],
    'rose': [Color(0xFFBE185D), Color(0xFFEC4899), Color(0xFFBE185D), Color(0xFFF9A8D4)],
  };

  /// Fonds du thème sombre : fond, surfaces, bordures.
  static const backgrounds = <String, List<Color>>{
    'nuit': [Color(0xFF110D1F), Color(0xFF19152C), Color(0xFF2B2546)],
    'ardoise': [Color(0xFF0F1419), Color(0xFF182029), Color(0xFF273241)],
    'oled': [Color(0xFF000000), Color(0xFF0C0C10), Color(0xFF22222A)],
  };

  static const namedGroupColors = <String, Color>{
    'gris': Color(0xFF8B8FA3),
    'violet': Color(0xFFA78BFA),
    'bleu': Color(0xFF60A5FA),
    'vert': Color(0xFF34D399),
    'orange': Color(0xFFFB923C),
    'rose': Color(0xFFF472B6),
  };

  static Color group(String g) => namedGroupColors[_groupColors[g] ?? 'gris']!;

  static Color parseHex(String hex) => Color(int.parse('FF${hex.substring(1)}', radix: 16));

  /// Rapport de contraste WCAG entre deux couleurs.
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  static void apply(Prefs p) {
    final s = p.settings;
    final theme = s['theme'];
    brightness = theme == 'light'
        ? Brightness.light
        : theme == 'system'
            ? PlatformDispatcher.instance.platformBrightness
            : Brightness.dark;
    final dark = brightness == Brightness.dark;

    if (s['accent'] == 'custom') {
      final c = parseHex(p.customAccent);
      a1 = c;
      a2 = Color.lerp(c, Colors.white, 0.25)!;
      accent = dark ? Color.lerp(c, Colors.white, 0.45)! : c;
    } else {
      final preset = accentPresets[s['accent']] ?? accentPresets['violet']!;
      a1 = preset[0];
      a2 = preset[1];
      accent = dark ? preset[3] : preset[2];
    }

    if (dark) {
      final b = backgrounds[s['background']] ?? backgrounds['nuit']!;
      bg = b[0];
      surface2 = b[1];
      line = b[2];
      ink = const Color(0xFFF4F2FB);
      muted = const Color(0xFFA39CBF);
      warn = const Color(0xFFFF8A80);
      ok = const Color(0xFF4ADE80);
      glow = Color.lerp(bg, a1, s['background'] == 'oled' ? 0.15 : 0.32)!;
    } else {
      bg = const Color(0xFFFBFAFF);
      surface2 = const Color(0xFFF1EEFB);
      line = const Color(0xFFDDD6F0);
      ink = const Color(0xFF17132A);
      muted = const Color(0xFF625A80);
      warn = const Color(0xFFC0261B);
      ok = const Color(0xFF0F8A5F);
      glow = Color.lerp(bg, a1, 0.14)!;
    }
    codeSize = s['codeSize'] == 'big' ? 34 : 26;
    _groupColors = Map.of(p.groupColors);
  }
}

ThemeData buildAppTheme() {
  final dark = AppColors.brightness == Brightness.dark;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: AppColors.line),
  );
  final scheme = dark
      ? ColorScheme.dark(
          primary: AppColors.a2,
          secondary: AppColors.accent,
          surface: AppColors.bg,
          onSurface: AppColors.ink,
          error: AppColors.warn,
        )
      : ColorScheme.light(
          primary: AppColors.a1,
          secondary: AppColors.accent,
          surface: AppColors.bg,
          onSurface: AppColors.ink,
          error: AppColors.warn,
        );
  return ThemeData(
    useMaterial3: true,
    brightness: AppColors.brightness,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(backgroundColor: AppColors.bg, foregroundColor: AppColors.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      hintStyle: TextStyle(color: AppColors.muted),
      prefixIconColor: AppColors.muted,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: AppColors.a2, width: 1.5)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface2,
      selectedColor: AppColors.line,
      showCheckmark: false,
      side: BorderSide.none,
      labelStyle: TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    canvasColor: AppColors.surface2,
    dividerColor: AppColors.line,
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        side: BorderSide(color: AppColors.line),
        minimumSize: const Size(0, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.accent),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.a1 : AppColors.line),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
