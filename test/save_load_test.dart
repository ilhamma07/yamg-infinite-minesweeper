import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_minesweeper/features/game/application/save_game_provider.dart';
import 'package:infinite_minesweeper/features/game/domain/camera_state.dart';
import 'package:infinite_minesweeper/features/game/domain/cell_state.dart';
import 'package:infinite_minesweeper/features/game/domain/game_state.dart';
import 'package:infinite_minesweeper/features/game/domain/score_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameState _sampleGame({int seed = 999}) => GameState(
      seed: seed,
      totalRevealed: 2,
      safeCenterX: 3,
      safeCenterY: -4,
      doubleScoreLeft: 5,
      collectedPowerUps: {'1,2'},
      revealedCells: {
        '0,0': const CellState(x: 0, y: 0, status: CellStatus.revealed, adjacentMines: 2),
        '1,0': const CellState(x: 1, y: 0, status: CellStatus.flagged, isMine: true),
      },
    );

void main() {
  group('domain JSON round-trip', () {
    test('GameState survives encode/decode', () {
      final g = _sampleGame();
      final back = GameState.fromJson(g.toJson());
      expect(back.seed, g.seed);
      expect(back.totalRevealed, g.totalRevealed);
      expect(back.safeCenterX, g.safeCenterX);
      expect(back.safeCenterY, g.safeCenterY);
      expect(back.doubleScoreLeft, g.doubleScoreLeft);
      expect(back.collectedPowerUps, g.collectedPowerUps);
      expect(back.revealedCells.length, g.revealedCells.length);
      expect(back.revealedCells['1,0']!.isMine, isTrue);
    });

    test('ScoreState survives encode/decode', () {
      const s = ScoreState(totalScore: 1234.5, correctFlags: 4, lastRevealTimeMs: 42);
      final back = ScoreState.fromJson(s.toJson());
      expect(back.totalScore, s.totalScore);
      expect(back.correctFlags, s.correctFlags);
      expect(back.lastRevealTimeMs, s.lastRevealTimeMs);
    });

    test('CameraState survives encode/decode', () {
      const cam = CameraState(offsetX: 12.5, offsetY: -7.0, zoom: 1.8);
      expect(CameraState.fromJson(cam.toJson()), cam);
    });
  });

  group('SaveGameNotifier', () {
    test('save then load returns the same run', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final notifier = c.read(saveGameProvider.notifier);

      await notifier.save(
        game: _sampleGame(),
        score: const ScoreState(totalScore: 500),
        camera: const CameraState(zoom: 2.0),
      );
      expect(c.read(saveGameProvider), isTrue);

      final loaded = await notifier.load();
      expect(loaded, isNotNull);
      expect(loaded!.game.seed, 999);
      expect(loaded.score.totalScore, 500);
      expect(loaded.camera.zoom, 2.0);
    });

    test('corrupted save auto-clears and returns null', () async {
      SharedPreferences.setMockInitialValues({
        'saved_game': 'not json',
        'saved_score': 'not json',
        'saved_camera': 'not json',
      });
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final notifier = c.read(saveGameProvider.notifier);

      expect(await notifier.load(), isNull);
      expect(c.read(saveGameProvider), isFalse);
    });
  });
}
