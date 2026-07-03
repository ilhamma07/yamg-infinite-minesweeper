import 'package:flutter/material.dart';

/// App-wide dark theme for the minimalist cyber/grid aesthetic.
class AppTheme {
  AppTheme._();

  /// Number colors by adjacent mine count (1-8).
  static const List<Color> numberColors = [
    Color(0xFF4FC3F7), // 1 - light blue
    Color(0xFF81C784), // 2 - green
    Color(0xFFE57373), // 3 - red
    Color(0xFF7E57C2), // 4 - purple
    Color(0xFFFF8A65), // 5 - orange
    Color(0xFF4DD0E1), // 6 - cyan
    Color(0xFFBDBDBD), // 7 - grey
    Color(0xFFFFD54F), // 8 - yellow
  ];

  static Color colorForNumber(int count) {
    if (count < 1 || count > 8) return Colors.white;
    return numberColors[count - 1];
  }

  /// Cell colors.
  static const Color cellHidden = Color(0xFF1A1A2E);
  static const Color cellHiddenBorder = Color(0xFF2A2A4A);
  static const Color cellRevealed = Color(0xFF0F0F1A);
  static const Color cellRevealedBorder = Color(0xFF1A1A30);
  static const Color cellMine = Color(0xFFB71C1C);
  static const Color cellFlagged = Color(0xFF1B5E20);

  /// Background color.
  static const Color background = Color(0xFF0A0A14);

  /// HUD colors.
  static const Color hudBackground = Color(0xCC0A0A14);
  static const Color hudText = Color(0xFFE0E0E0);
  static const Color hudAccent = Color(0xFF4FC3F7);
  static const Color hudScore = Color(0xFF81C784);

  /// Game over overlay.
  static const Color overlayBackground = Color(0xDD0A0A14);
  static const Color gameOverText = Color(0xFFE57373);

  static ThemeData get darkTheme => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: hudAccent,
          surface: background,
        ),
        fontFamily: 'monospace',
        textTheme: const TextTheme(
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
          bodyLarge: TextStyle(
            color: hudText,
            fontSize: 16,
          ),
          bodyMedium: TextStyle(
            color: hudText,
            fontSize: 14,
          ),
          labelSmall: TextStyle(
            color: Color(0xFF888888),
            fontSize: 10,
            letterSpacing: 1.5,
          ),
        ),
      );
}
