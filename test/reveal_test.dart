import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_minesweeper/core/constants.dart';
import 'package:infinite_minesweeper/core/prefs_provider.dart';
import 'package:infinite_minesweeper/features/game/application/game_provider.dart';
import 'package:infinite_minesweeper/features/game/domain/cell_state.dart';
import 'package:infinite_minesweeper/features/game/domain/game_state.dart';
import 'package:infinite_minesweeper/features/game/domain/world_generator.dart';
import 'package:infinite_minesweeper/features/settings/application/feedback_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// No-op feedback so tests never touch audio/haptics platform channels.
class _NoopFeedback implements FeedbackController {
  @override
  void fire(FeedbackEvent event) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

ProviderContainer _makeContainer() {
  SharedPreferences.setMockInitialValues({});
  return ProviderContainer(
    overrides: [feedbackProvider.overrideWithValue(_NoopFeedback())],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('reveal', () {
    test('first tap centers a mine-free safe zone and reveals area', () {
      final c = _makeContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);

      game.revealCell(7, 3);
      final state = c.read(gameProvider);

      // Safe center moved to the tapped cell.
      expect(state.safeCenterX, 7);
      expect(state.safeCenterY, 3);
      // Something got revealed and none of it is a mine.
      expect(state.totalRevealed, greaterThan(0));
      for (final cell in state.revealedCells.values) {
        expect(cell.isMine, isFalse);
        expect(cell.status, CellStatus.revealed);
      }
    });

    test('flood fill never exceeds the cap', () {
      final c = _makeContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);

      game.revealCell(0, 0);
      expect(c.read(gameProvider).totalRevealed, lessThanOrEqualTo(kMaxFloodFillCells));
    });

    test('toggleFlag adds then removes a flag', () {
      final c = _makeContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);

      // Start the game so isPlaying/first-reveal rules are satisfied.
      game.revealCell(0, 0);

      // Pick a far hidden cell to flag.
      const fx = 100, fy = 100;
      game.toggleFlag(fx, fy);
      expect(
        c.read(gameProvider).revealedCells[CellState.key(fx, fy)]?.status,
        CellStatus.flagged,
      );

      game.toggleFlag(fx, fy);
      expect(c.read(gameProvider).revealedCells[CellState.key(fx, fy)], isNull);
    });

    test('revealing a mine with no lives ends the game', () async {
      final c = _makeContainer();
      final game = c.read(gameProvider.notifier);
      // Settle the async save-clear (fired on game over) before disposing.
      await c.read(sharedPrefsProvider.future);

      // Deterministic first reveal.
      game.revealCell(0, 0);
      final seed = c.read(gameProvider).seed;
      final cx = c.read(gameProvider).safeCenterX;
      final cy = c.read(gameProvider).safeCenterY;
      final world = WorldGenerator(seed, safeCenterX: cx, safeCenterY: cy);

      // Find a mine somewhere and tap it (no lives in inventory by default).
      (int, int)? mine;
      for (int x = -30; x <= 30 && mine == null; x++) {
        for (int y = -30; y <= 30; y++) {
          if (world.isMine(x, y)) {
            mine = (x, y);
            break;
          }
        }
      }
      expect(mine, isNotNull, reason: 'expected at least one mine nearby');

      game.revealCell(mine!.$1, mine.$2);
      expect(c.read(gameProvider).status, GameStatus.gameOver);

      // Let the async save-clear finish before disposing the container.
      await Future<void>.delayed(Duration.zero);
      c.dispose();
    });
  });
}
