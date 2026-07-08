import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';

const _highScoreKey = 'high_score';

/// Provides persistent high score storage.
final highScoreProvider = NotifierProvider<HighScoreNotifier, int>(HighScoreNotifier.new);

class HighScoreNotifier extends Notifier<int> {
  @override
  int build() {
    // Load high score asynchronously; state starts at 0.
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = prefs.getInt(_highScoreKey) ?? 0;
    });
    return 0;
  }

  /// Submit a score. Returns `true` if it's a new high score.
  Future<bool> submit(int score) async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    if (score > state) {
      state = score;
      await prefs.setInt(_highScoreKey, score);
      return true;
    }
    return false;
  }

  /// Reset the local high score (e.g. on sign-out or account deletion).
  Future<void> reset() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_highScoreKey);
    state = 0;
  }

  /// Set the local high score to a specific value (e.g. when restoring
  /// from an existing account's leaderboard data).
  Future<void> restore(int score) async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    state = score;
    await prefs.setInt(_highScoreKey, score);
  }
}
