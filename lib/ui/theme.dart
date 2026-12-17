import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../kinship/engine.dart';
import '../state/app_state.dart';

/// "Lantern festival storybook" palette.
class Pal {
  static const cinnabar = Color(0xFFD7263D);
  static const cinnabarDeep = Color(0xFF9E1B32);
  static const gold = Color(0xFFF6B93B);
  static const goldDeep = Color(0xFFD98E04);
  static const jade = Color(0xFF2BA57A);
  static const jadeDeep = Color(0xFF1B7356);
  static const ink = Color(0xFF2B1B17);
  static const paper = Color(0xFFFFF7EA);
  static const peach = Color(0xFFFFD9B8);
  static const sky = Color(0xFF3D8BD9);
  static const skyDeep = Color(0xFF235FA0);
  static const rose = Color(0xFFE35D8C);
  static const roseDeep = Color(0xFFA83563);
  static const violet = Color(0xFF8A5CF6);
  static const violetDeep = Color(0xFF5B34C4);
  static const tangerine = Color(0xFFF28C28);
  static const tangerineDeep = Color(0xFFB85E0A);

  // night
  static const night1 = Color(0xFF0F1433);
  static const night2 = Color(0xFF2A2160);
  static const nightCard = Color(0xFF26214D);

  static (Color, Color) side(Side s) => switch (s) {
        Side.self => (gold, goldDeep),
        Side.paternal => (sky, skyDeep),
        Side.maternal => (rose, roseDeep),
        Side.spouse => (violet, violetDeep),
        Side.descendant => (jade, jadeDeep),
        Side.sibling => (tangerine, tangerineDeep),
        Side.other => (const Color(0xFF8D8D99), const Color(0xFF5F5F6B)),
      };
}

class Fonts {
  /// Tests turn this off so no fonts are fetched from the network.
  static bool useGoogleFonts = true;

  static TextStyle display(double size, {Color? color, FontWeight w = FontWeight.w600}) => useGoogleFonts
      ? GoogleFonts.mitr(fontSize: size, fontWeight: w, color: color, height: 1.15)
      : TextStyle(fontSize: size, fontWeight: w, color: color, height: 1.15);
  static TextStyle body(double size, {Color? color, FontWeight w = FontWeight.w400}) => useGoogleFonts
      ? GoogleFonts.prompt(fontSize: size, fontWeight: w, color: color, height: 1.35)
      : TextStyle(fontSize: size, fontWeight: w, color: color, height: 1.35);
}

ThemeData buildTheme(bool dark) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Pal.cinnabar,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: Pal.cinnabar,
    secondary: Pal.gold,
    tertiary: Pal.jade,
    surface: dark ? Pal.nightCard : Pal.paper,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: Fonts.useGoogleFonts ? GoogleFonts.prompt().fontFamily : null,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: dark ? Colors.white : Pal.ink,
      displayColor: dark ? Colors.white : Pal.ink,
    ),
    scaffoldBackgroundColor: dark ? Pal.night1 : Pal.paper,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Pal.ink,
      contentTextStyle: Fonts.body(15, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? Colors.white.withValues(alpha: .08) : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Pal.jade : null),
    ),
  );
}

extension Ctx on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  /// For build methods: rebuilds when the setting changes.
  bool get reduceMotion =>
      Provider.of<AppState>(this).reduceMotion ||
      MediaQuery.maybeDisableAnimationsOf(this) == true;

  /// For event handlers and callbacks: reads without listening.
  bool get reduceMotionNow =>
      Provider.of<AppState>(this, listen: false).reduceMotion ||
      (MediaQuery.maybeOf(this)?.disableAnimations ?? false);
  Color get ink => isDark ? Colors.white : Pal.ink;
  Color get card => isDark ? Pal.nightCard : Colors.white;
}
