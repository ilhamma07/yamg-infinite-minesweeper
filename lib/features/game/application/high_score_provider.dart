import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _highScoreKey = 'high_score';

/// Provides persistent high score storage.
final highScoreProvider =
    StateNotifierProvider<HighScoreNotifier, int>((ref) {
  return HighScoreNotifier();
});

class HighScoreNotifier extends StateNotifier<int> {
  HighScoreNotifier() : super(0) {
    _loaded = _load();
  }

  late final Future<void> _loaded;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getInt(_highScoreKey) ?? 0;
  }

  /// Submit a score. Returns `true` if it's a new high score.
  Future<bool> submit(int score) async {
    await _loaded;
    if (score > state) {
      state = score;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_highScoreKey, score);
      return true;
    }
    return false;
  }
}
