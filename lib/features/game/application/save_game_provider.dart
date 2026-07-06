import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/camera_state.dart';
import '../domain/game_state.dart';
import '../domain/score_state.dart';

const _gameKey = 'saved_game';
const _scoreKey = 'saved_score';
const _cameraKey = 'saved_camera';

/// Tracks whether a saved game exists and provides save/load/clear.
final saveGameProvider =
    StateNotifierProvider<SaveGameNotifier, bool>((ref) {
  return SaveGameNotifier();
});

class SaveGameNotifier extends StateNotifier<bool> {
  SaveGameNotifier() : super(false) {
    _loaded = _checkExists();
  }

  late final Future<void> _loaded;

  Future<void> _checkExists() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.containsKey(_gameKey);
  }

  /// Save the current game, score, and camera state.
  Future<void> save({
    required GameState game,
    required ScoreState score,
    required CameraState camera,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_gameKey, game.toJson());
    await prefs.setString(_scoreKey, score.toJson());
    await prefs.setString(_cameraKey, camera.toJson());
    state = true;
  }

  /// Load a previously saved game. Returns null if no save exists.
  Future<({GameState game, ScoreState score, CameraState camera})?> load() async {
    await _loaded;
    final prefs = await SharedPreferences.getInstance();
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_gameKey);
    await prefs.remove(_scoreKey);
    await prefs.remove(_cameraKey);
    state = false;
  }
}
