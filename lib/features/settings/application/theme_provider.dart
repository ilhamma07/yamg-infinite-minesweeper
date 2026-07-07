import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme.dart';

const _themeKey = 'game_theme';

/// Provides the current theme type and persists changes.
final themeProvider = NotifierProvider<ThemeNotifier, GameThemeType>(ThemeNotifier.new);

class ThemeNotifier extends Notifier<GameThemeType> {
  late final Future<void> _loaded;

  @override
  GameThemeType build() {
    _loaded = _load();
    return GameThemeType.dark;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    final name = prefs.getString(_themeKey);
    if (name != null) {
      final type = GameThemeType.values.where((t) => t.name == name).firstOrNull;
      if (type != null) {
        AppTheme.setTheme(type);
        state = type;
        _updateSystemUI();
      }
    }
  }

  Future<void> setTheme(GameThemeType type) async {
    await _loaded;
    AppTheme.setTheme(type);
    state = type;
    _updateSystemUI();
    final prefs = await SharedPreferences.getInstance();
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
