import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';
import '../domain/camera_state.dart';
import '../domain/game_state.dart';
import '../domain/score_state.dart';

const _gameKey = 'saved_game';
const _scoreKey = 'saved_score';
const _cameraKey = 'saved_camera';

const _dailyGameKey = 'saved_daily_game';
const _dailyScoreKey = 'saved_daily_score';
const _dailyCameraKey = 'saved_daily_camera';
const _dailyCompletedKey = 'daily_completed_date';

/// Tracks whether a saved game exists and provides save/load/clear.
final saveGameProvider = NotifierProvider<SaveGameNotifier, bool>(SaveGameNotifier.new);

class SaveGameNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = prefs.containsKey(_gameKey);
    });
    return false;
  }

  /// Save the current game, score, and camera state.
  Future<void> save({
    required GameState game,
    required ScoreState score,
    required CameraState camera,
  }) async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_gameKey, game.toJson());
    await prefs.setString(_scoreKey, score.toJson());
    await prefs.setString(_cameraKey, camera.toJson());
    state = true;
  }

  /// Load a previously saved game. Returns null if no save exists.
  Future<({GameState game, ScoreState score, CameraState camera})?> load() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    final gameJson = prefs.getString(_gameKey);
    final scoreJson = prefs.getString(_scoreKey);
    final cameraJson = prefs.getString(_cameraKey);
    if (gameJson == null || scoreJson == null || cameraJson == null) {
      return null;
    }
    try {
      return (
        game: GameState.fromJson(gameJson),
        score: ScoreState.fromJson(scoreJson),
        camera: CameraState.fromJson(cameraJson),
      );
    } catch (_) {
      // Corrupted save — clear it
      await clear();
      return null;
    }
  }

  /// Delete the saved game.
  Future<void> clear() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_gameKey);
    await prefs.remove(_scoreKey);
    await prefs.remove(_cameraKey);
    state = false;
  }
}

// ─────────────────────────────────────────────────────────────
//  Daily challenge save/completion tracking
// ─────────────────────────────────────────────────────────────

String _todayDateKey() {
  final now = DateTime.now().toUtc();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

/// Whether today's daily challenge has an in-progress save.
final dailySaveProvider = NotifierProvider<DailySaveNotifier, bool>(DailySaveNotifier.new);

class DailySaveNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      // Only valid if the saved date matches today
      final savedGame = prefs.getString(_dailyGameKey);
      if (savedGame != null) {
        try {
          final game = GameState.fromJson(savedGame);
          final savedDate = _seedToDateKey(game.seed);
          state = savedDate == _todayDateKey();
        } catch (_) {
          state = false;
        }
      }
    });
    return false;
  }

  /// ponytail: seed is YYYYMMDD, reconstruct the date key
  String _seedToDateKey(int seed) {
    final y = seed ~/ 10000;
    final m = (seed % 10000) ~/ 100;
    final d = seed % 100;
    return '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  }

  Future<void> save({
    required GameState game,
    required ScoreState score,
    required CameraState camera,
  }) async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_dailyGameKey, game.toJson());
    await prefs.setString(_dailyScoreKey, score.toJson());
    await prefs.setString(_dailyCameraKey, camera.toJson());
    state = true;
  }

  Future<({GameState game, ScoreState score, CameraState camera})?> load() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    final gameJson = prefs.getString(_dailyGameKey);
    final scoreJson = prefs.getString(_dailyScoreKey);
    final cameraJson = prefs.getString(_dailyCameraKey);
    if (gameJson == null || scoreJson == null || cameraJson == null) return null;
    try {
      final game = GameState.fromJson(gameJson);
      // Only valid if it's today's daily
      final savedDate = _seedToDateKey(game.seed);
      if (savedDate != _todayDateKey()) {
        await clear();
        return null;
      }
      return (
        game: game,
        score: ScoreState.fromJson(scoreJson),
        camera: CameraState.fromJson(cameraJson),
      );
    } catch (_) {
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_dailyGameKey);
    await prefs.remove(_dailyScoreKey);
    await prefs.remove(_dailyCameraKey);
    state = false;
  }
}

/// Whether today's daily challenge has been completed (game over).
final dailyCompletedProvider = NotifierProvider<DailyCompletedNotifier, bool>(
  DailyCompletedNotifier.new,
);

class DailyCompletedNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = prefs.getString(_dailyCompletedKey) == _todayDateKey();
    });
    return false;
  }

  Future<void> markCompleted() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_dailyCompletedKey, _todayDateKey());
    state = true;
  }

  Future<void> reset() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_dailyCompletedKey);
    state = false;
  }
}
