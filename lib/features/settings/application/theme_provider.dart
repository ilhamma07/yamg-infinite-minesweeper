import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';
import '../../../core/theme.dart';

const _themeKey = 'game_theme';

/// Provides the current theme type and persists changes.
final themeProvider = NotifierProvider<ThemeNotifier, GameThemeType>(ThemeNotifier.new);

class ThemeNotifier extends Notifier<GameThemeType> {
  @override
  GameThemeType build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      final name = prefs.getString(_themeKey);
      if (name != null) {
        final type = GameThemeType.values.where((t) => t.name == name).firstOrNull;
        if (type != null) {
          AppTheme.setTheme(type);
          state = type;
          _updateSystemUI();
        }
      }
    });
    return GameThemeType.dark;
  }

  Future<void> setTheme(GameThemeType type) async {
    AppTheme.setTheme(type);
    state = type;
    _updateSystemUI();
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_themeKey, type.name);
  }

  /// Update system UI overlay to match the current theme brightness.
  void _updateSystemUI() {
    final brightness = AppTheme.colors.brightness;
    final iconBrightness = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: iconBrightness,
        systemNavigationBarColor: AppTheme.background,
        systemNavigationBarIconBrightness: iconBrightness,
      ),
    );
  }
}
