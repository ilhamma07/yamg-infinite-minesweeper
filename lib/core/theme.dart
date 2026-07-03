import 'package:flutter/material.dart';

/// Available theme types.
enum GameThemeType {
  dark('DARK'),
  light('LIGHT'),
  neon('NEON'),
  pastel('PASTEL'),
  ocean('OCEAN'),
  midnight('MIDNIGHT');

  const GameThemeType(this.displayName);
  final String displayName;
}

/// Complete color set for a game theme.
class GameColorScheme {
  const GameColorScheme({
    required this.numberColors,
    required this.cellHidden,
    required this.cellHiddenBorder,
    required this.cellRevealed,
    required this.cellRevealedBorder,
    required this.cellMine,
    required this.cellFlagged,
    required this.background,
    required this.hudBackground,
    required this.hudText,
    required this.hudAccent,
    required this.hudScore,
    required this.overlayBackground,
    required this.gameOverText,
    required this.brightness,
  });

  final List<Color> numberColors;
  final Color cellHidden;
  final Color cellHiddenBorder;
  final Color cellRevealed;
  final Color cellRevealedBorder;
  final Color cellMine;
  final Color cellFlagged;
  final Color background;
  final Color hudBackground;
  final Color hudText;
  final Color hudAccent;
  final Color hudScore;
  final Color overlayBackground;
  final Color gameOverText;
  final Brightness brightness;

  Color colorForNumber(int count) {
    if (count < 1 || count > 8) return hudText;
    return numberColors[count - 1];
  }
}

/// All built-in theme color schemes.
const _themes = <GameThemeType, GameColorScheme>{
  // ── Dark (original) ──────────────────────────────────────────
  GameThemeType.dark: GameColorScheme(
    brightness: Brightness.dark,
    numberColors: [
      Color(0xFF4FC3F7), // 1 - light blue
      Color(0xFF81C784), // 2 - green
      Color(0xFFE57373), // 3 - red
      Color(0xFF7E57C2), // 4 - purple
      Color(0xFFFF8A65), // 5 - orange
      Color(0xFF4DD0E1), // 6 - cyan
      Color(0xFFBDBDBD), // 7 - grey
      Color(0xFFFFD54F), // 8 - yellow
    ],
    cellHidden: Color(0xFF1A1A2E),
    cellHiddenBorder: Color(0xFF2A2A4A),
    cellRevealed: Color(0xFF0F0F1A),
    cellRevealedBorder: Color(0xFF1A1A30),
    cellMine: Color(0xFFB71C1C),
    cellFlagged: Color(0xFF1B5E20),
    background: Color(0xFF0A0A14),
    hudBackground: Color(0xCC0A0A14),
    hudText: Color(0xFFE0E0E0),
    hudAccent: Color(0xFF4FC3F7),
    hudScore: Color(0xFF81C784),
    overlayBackground: Color(0xDD0A0A14),
    gameOverText: Color(0xFFE57373),
  ),

  // ── Light ────────────────────────────────────────────────────
  GameThemeType.light: GameColorScheme(
    brightness: Brightness.light,
    numberColors: [
      Color(0xFF1976D2), // 1 - blue
      Color(0xFF388E3C), // 2 - green
      Color(0xFFD32F2F), // 3 - red
      Color(0xFF7B1FA2), // 4 - purple
      Color(0xFFE65100), // 5 - orange
      Color(0xFF00838F), // 6 - teal
      Color(0xFF616161), // 7 - grey
      Color(0xFFF9A825), // 8 - amber
    ],
    cellHidden: Color(0xFFE0E0E0),
    cellHiddenBorder: Color(0xFFBDBDBD),
    cellRevealed: Color(0xFFF5F5F5),
    cellRevealedBorder: Color(0xFFE0E0E0),
    cellMine: Color(0xFFEF5350),
    cellFlagged: Color(0xFF66BB6A),
    background: Color(0xFFFAFAFA),
    hudBackground: Color(0xDDFAFAFA),
    hudText: Color(0xFF212121),
    hudAccent: Color(0xFF1976D2),
    hudScore: Color(0xFF388E3C),
    overlayBackground: Color(0xDDFAFAFA),
    gameOverText: Color(0xFFD32F2F),
  ),

  // ── Neon ─────────────────────────────────────────────────────
  GameThemeType.neon: GameColorScheme(
    brightness: Brightness.dark,
    numberColors: [
      Color(0xFF00FFFF), // 1 - cyan
      Color(0xFF39FF14), // 2 - neon green
      Color(0xFFFF073A), // 3 - neon red
      Color(0xFFBF40BF), // 4 - neon purple
      Color(0xFFFF6700), // 5 - neon orange
      Color(0xFF00BFFF), // 6 - deep sky blue
      Color(0xFFAAAAAA), // 7 - grey
      Color(0xFFFFFF00), // 8 - neon yellow
    ],
    cellHidden: Color(0xFF0D0D1A),
    cellHiddenBorder: Color(0xFF1A0033),
    cellRevealed: Color(0xFF060612),
    cellRevealedBorder: Color(0xFF150030),
    cellMine: Color(0xFFFF073A),
    cellFlagged: Color(0xFF00802B),
    background: Color(0xFF050510),
    hudBackground: Color(0xCC050510),
    hudText: Color(0xFFE0E0FF),
    hudAccent: Color(0xFF00FFFF),
    hudScore: Color(0xFF39FF14),
    overlayBackground: Color(0xDD050510),
    gameOverText: Color(0xFFFF073A),
  ),

  // ── Pastel ───────────────────────────────────────────────────
  GameThemeType.pastel: GameColorScheme(
    brightness: Brightness.light,
    numberColors: [
      Color(0xFF7EB8DA), // 1 - pastel blue
      Color(0xFF8FBC8F), // 2 - dark sea green
      Color(0xFFE8917A), // 3 - pastel red
      Color(0xFFA88BC5), // 4 - pastel purple
      Color(0xFFF4A460), // 5 - sandy brown
      Color(0xFF7EC8C8), // 6 - pastel teal
      Color(0xFF999999), // 7 - grey
      Color(0xFFE8C84A), // 8 - pastel gold
    ],
    cellHidden: Color(0xFFE8DDD3),
    cellHiddenBorder: Color(0xFFD4C5B5),
    cellRevealed: Color(0xFFF5F0EB),
    cellRevealedBorder: Color(0xFFE8DDD3),
    cellMine: Color(0xFFE87E7E),
    cellFlagged: Color(0xFF8FBC8F),
    background: Color(0xFFF8F3EE),
    hudBackground: Color(0xDDF8F3EE),
    hudText: Color(0xFF4A4040),
    hudAccent: Color(0xFF7EB8DA),
    hudScore: Color(0xFF8FBC8F),
    overlayBackground: Color(0xDDF8F3EE),
    gameOverText: Color(0xFFE87E7E),
  ),

  // ── Ocean ────────────────────────────────────────────────────
  GameThemeType.ocean: GameColorScheme(
    brightness: Brightness.dark,
    numberColors: [
      Color(0xFF64DFDF), // 1 - aqua
      Color(0xFF48BF84), // 2 - sea green
      Color(0xFFFF6B6B), // 3 - coral
      Color(0xFF9B5DE5), // 4 - purple
      Color(0xFFF4845F), // 5 - salmon
      Color(0xFF00B4D8), // 6 - cerulean
      Color(0xFF90A4AE), // 7 - blue grey
      Color(0xFFFFD166), // 8 - gold
    ],
    cellHidden: Color(0xFF0A2A3C),
    cellHiddenBorder: Color(0xFF143D55),
    cellRevealed: Color(0xFF06192A),
    cellRevealedBorder: Color(0xFF0F3049),
    cellMine: Color(0xFFFF6B6B),
    cellFlagged: Color(0xFF1A6B50),
    background: Color(0xFF041220),
    hudBackground: Color(0xCC041220),
    hudText: Color(0xFFD0E8F0),
    hudAccent: Color(0xFF64DFDF),
    hudScore: Color(0xFF48BF84),
    overlayBackground: Color(0xDD041220),
    gameOverText: Color(0xFFFF6B6B),
  ),

  // ── Midnight ─────────────────────────────────────────────────
  GameThemeType.midnight: GameColorScheme(
    brightness: Brightness.dark,
    numberColors: [
      Color(0xFFBB86FC), // 1 - light purple
      Color(0xFF03DAC6), // 2 - teal
      Color(0xFFCF6679), // 3 - muted red
      Color(0xFFD4A5FF), // 4 - lavender
      Color(0xFFFFB74D), // 5 - amber
      Color(0xFF80DEEA), // 6 - light cyan
      Color(0xFF9E9E9E), // 7 - grey
      Color(0xFFFFE082), // 8 - light yellow
    ],
    cellHidden: Color(0xFF1E1233),
    cellHiddenBorder: Color(0xFF2D1B4E),
    cellRevealed: Color(0xFF120A24),
    cellRevealedBorder: Color(0xFF221540),
    cellMine: Color(0xFFCF6679),
    cellFlagged: Color(0xFF1B5E42),
    background: Color(0xFF0D0620),
    hudBackground: Color(0xCC0D0620),
    hudText: Color(0xFFE0D8F0),
    hudAccent: Color(0xFFBB86FC),
    hudScore: Color(0xFF03DAC6),
    overlayBackground: Color(0xDD0D0620),
    gameOverText: Color(0xFFCF6679),
  ),
};

/// App-wide theme accessor.
///
/// Call [AppTheme.setTheme] to switch themes. All color properties
/// delegate to the current [GameColorScheme]. Screens should use
/// [AppTheme.colors] or the static accessors.
class AppTheme {
  AppTheme._();

  static GameThemeType _current = GameThemeType.dark;

  /// The active color scheme.
  static GameColorScheme get colors => _themes[_current]!;

  /// Switch to a different theme.
  static void setTheme(GameThemeType type) => _current = type;

  /// Get colors for a specific theme type (for previews).
  static GameColorScheme colorsFor(GameThemeType type) => _themes[type]!;

  // ── Convenience accessors (keep existing call-sites working) ──

  static Color get cellHidden => colors.cellHidden;
  static Color get cellHiddenBorder => colors.cellHiddenBorder;
  static Color get cellRevealed => colors.cellRevealed;
  static Color get cellRevealedBorder => colors.cellRevealedBorder;
  static Color get cellMine => colors.cellMine;
  static Color get cellFlagged => colors.cellFlagged;
  static Color get background => colors.background;
  static Color get hudBackground => colors.hudBackground;
  static Color get hudText => colors.hudText;
  static Color get hudAccent => colors.hudAccent;
  static Color get hudScore => colors.hudScore;
  static Color get overlayBackground => colors.overlayBackground;
  static Color get gameOverText => colors.gameOverText;

  static Color colorForNumber(int count) => colors.colorForNumber(count);

  static ThemeData get themeData => ThemeData(
        brightness: colors.brightness,
        scaffoldBackgroundColor: background,
        colorScheme: colors.brightness == Brightness.dark
            ? ColorScheme.dark(primary: hudAccent, surface: background)
            : ColorScheme.light(primary: hudAccent, surface: background),
        fontFamily: 'monospace',
        textTheme: TextTheme(
          headlineLarge: TextStyle(
            color: hudText,
            fontSize: 28,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
          headlineMedium: TextStyle(
            color: hudText,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: TextStyle(color: hudText, fontSize: 16),
          bodyMedium: TextStyle(color: hudText, fontSize: 14),
          labelSmall: TextStyle(
            color: hudText.withValues(alpha: 0.5),
            fontSize: 10,
            letterSpacing: 1.5,
          ),
        ),
      );
}
