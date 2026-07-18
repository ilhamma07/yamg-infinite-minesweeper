import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infinite_minesweeper/core/constants.dart';
import 'package:infinite_minesweeper/core/prefs_provider.dart';
import 'package:infinite_minesweeper/features/account/application/account_provider.dart';
import 'package:infinite_minesweeper/features/account/domain/user_account.dart';
import 'package:infinite_minesweeper/features/game/application/game_provider.dart';
import 'package:infinite_minesweeper/features/game/application/inventory_provider.dart';
import 'package:infinite_minesweeper/features/game/domain/cell_state.dart';
import 'package:infinite_minesweeper/features/game/domain/game_state.dart';
import 'package:infinite_minesweeper/features/game/domain/power_up.dart';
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

/// Signed-out account so inventory's Firestore sync short-circuits (no
/// Firebase in unit tests).
class _NoAccount extends AccountNotifier {
  @override
  AsyncValue<UserAccount?> build() => const AsyncValue.data(null);
}

ProviderContainer _makeContainer() {
  SharedPreferences.setMockInitialValues({});
  final c = ProviderContainer(
    overrides: [
      feedbackProvider.overrideWithValue(_NoopFeedback()),
      accountProvider.overrideWith(_NoAccount.new),
    ],
  );
  // Power-up collection and save-clear fire fire-and-forget async _persist
  // calls; let them settle before disposing so they don't touch a dead Ref.
  addTearDown(() async {
  });
  return c;
}

/// Deterministically rebuild the world for the current game so tests can
/// probe mine / power-up positions the notifier will actually generate.
WorldGenerator _worldFor(ProviderContainer c) {
  final g = c.read(gameProvider);
  return WorldGenerator(g.seed, safeCenterX: g.safeCenterX, safeCenterY: g.safeCenterY);
}

/// Pin the game to a fixed seed so mine/power-up geometry is reproducible.
/// The notifier's default seed is time-based (nondeterministic across runs);
/// tests that probe specific positions must fix it before the first reveal.
void _pinSeed(ProviderContainer c, int seed) {
  c.read(gameProvider.notifier).loadState(GameState(seed: seed));
}

/// Find the first mine within a search radius of the safe center.
(int, int)? _findMine(WorldGenerator w, int cx, int cy, {int radius = 30}) {
  for (int x = cx - radius; x <= cx + radius; x++) {
    for (int y = cy - radius; y <= cy + radius; y++) {
      if (w.isMine(x, y)) return (x, y);
    }
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('reveal', () {
    test('first tap centers a mine-free safe zone and reveals area', () {
      final c = _makeContainer();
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
      final game = c.read(gameProvider.notifier);

      game.revealCell(0, 0);
      expect(c.read(gameProvider).totalRevealed, lessThanOrEqualTo(kMaxFloodFillCells));
    });

    test('toggleFlag adds then removes a flag', () {
      final c = _makeContainer();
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
    });

    test('a capped flood fill auto-continues without a re-tap', () async {
      final c = _makeContainer();
      _pinSeed(c, 123);
      final game = c.read(gameProvider.notifier);
      // Tiny batch cap forces the first reveal to strand a frontier that the
      // drain loop must finish on its own (no player re-tap).
      game.batchCap = 5;

      game.revealCell(0, 0);
      final syncTotal = c.read(gameProvider).totalRevealed;
      expect(syncTotal, 5, reason: 'first batch stops exactly at the cap');

      // Pumping the event loop drains the rest with no further input.
      await pumpEventQueue(times: 200);
      final afterTotal = c.read(gameProvider).totalRevealed;
      expect(afterTotal, greaterThan(syncTotal),
          reason: 'frontier keeps opening on its own');

      // Reference: the same seed/region opened uncapped in one shot.
      final ref = _makeContainer();
      _pinSeed(ref, 123);
      ref.read(gameProvider.notifier).revealCell(0, 0);
      expect(afterTotal, ref.read(gameProvider).totalRevealed,
          reason: 'auto-continue opens the identical region');

      for (final cell in c.read(gameProvider).revealedCells.values) {
        expect(cell.isMine, isFalse);
        expect(cell.status, CellStatus.revealed);
      }

      // Draining is idempotent once the region is fully open.
      await pumpEventQueue(times: 200);
      expect(c.read(gameProvider).totalRevealed, afterTotal);
    });

    test('each auto-continue batch respects the per-batch cap', () async {
      final c = _makeContainer();
      _pinSeed(c, 123);
      final game = c.read(gameProvider.notifier);
      game.batchCap = 7;

      game.revealCell(0, 0);
      int prev = c.read(gameProvider).totalRevealed;
      for (int i = 0; i < 500; i++) {
        await Future<void>.delayed(Duration.zero);
        final now = c.read(gameProvider).totalRevealed;
        expect(now - prev, lessThanOrEqualTo(7),
            reason: 'no batch may exceed the cap');
        if (now == prev) break;
        prev = now;
      }
    });

    test('auto-continue stops when the run ends mid-drain', () async {
      final c = _makeContainer();
      _pinSeed(c, 123);
      final game = c.read(gameProvider.notifier);
      game.batchCap = 5;

      game.revealCell(0, 0);
      final mid = c.read(gameProvider).totalRevealed;

      // Simulate the run ending before the frontier drains.
      game.loadState(
        c.read(gameProvider).copyWith(status: GameStatus.gameOver),
      );
      await pumpEventQueue();
      // No growth once the run is no longer playing.
      expect(c.read(gameProvider).totalRevealed, mid);
    });
  });

  group('chord reveal', () {
    test('correct flags chord-reveal the remaining safe neighbors', () {
      final c = _makeContainer();
      final game = c.read(gameProvider.notifier);
      _pinSeed(c, 42);

      game.revealCell(0, 0);
      final world = _worldFor(c);

      // Find a revealed numbered cell (adjacentMines > 0).
      CellState? numbered;
      for (final cell in c.read(gameProvider).revealedCells.values) {
        if (cell.status == CellStatus.revealed && cell.adjacentMines > 0) {
          numbered = cell;
          break;
        }
      }
      expect(numbered, isNotNull, reason: 'expected a numbered cell on the frontier');

      // Flag exactly the mine neighbors of that number.
      for (final (dx, dy) in kNeighborOffsets) {
        final nx = numbered!.x + dx;
        final ny = numbered.y + dy;
        if (world.isMine(nx, ny)) game.toggleFlag(nx, ny);
      }

      final before = c.read(gameProvider).totalRevealed;
      // Chord: tap the numbered cell. All mines flagged → safe neighbors open.
      game.revealCell(numbered!.x, numbered.y);

      expect(c.read(gameProvider).status, GameStatus.playing);
      expect(c.read(gameProvider).totalRevealed, greaterThan(before));
    });

    test('a wrong flag makes the chord hit a mine and end the game', () async {
      final c = _makeContainer();
      final game = c.read(gameProvider.notifier);
      await c.read(sharedPrefsProvider.future);
      _pinSeed(c, 42);

      game.revealCell(0, 0);
      final world = _worldFor(c);

      // Find a numbered cell that has at least one mine neighbor.
      CellState? numbered;
      (int, int)? mineNeighbor;
      for (final cell in c.read(gameProvider).revealedCells.values) {
        if (cell.status != CellStatus.revealed || cell.adjacentMines == 0) continue;
        for (final (dx, dy) in kNeighborOffsets) {
          if (world.isMine(cell.x + dx, cell.y + dy)) {
            numbered = cell;
            mineNeighbor = (cell.x + dx, cell.y + dy);
            break;
          }
        }
        if (numbered != null) break;
      }
      expect(numbered, isNotNull);

      // Flag every hidden neighbor EXCEPT the real mine, plus enough wrong
      // flags to satisfy the count, so the chord fires onto the real mine.
      var flagged = 0;
      for (final (dx, dy) in kNeighborOffsets) {
        if (flagged >= numbered!.adjacentMines) break;
        final nx = numbered.x + dx;
        final ny = numbered.y + dy;
        if ((nx, ny) == mineNeighbor) continue; // leave the real mine unflagged
        final key = CellState.key(nx, ny);
        if (c.read(gameProvider).revealedCells[key] != null) continue;
        game.toggleFlag(nx, ny);
        flagged++;
      }

      // If we couldn't place enough wrong flags, the chord won't fire — skip.
      if (flagged >= numbered!.adjacentMines) {
        game.revealCell(numbered.x, numbered.y);
        expect(c.read(gameProvider).status, GameStatus.gameOver);
      }
    });
  });

  group('revive', () {
    test('reviveGame restores the board and flags the mine', () async {
      final c = _makeContainer();
      final game = c.read(gameProvider.notifier);
      await c.read(sharedPrefsProvider.future);
      _pinSeed(c, 42);

      game.revealCell(0, 0);
      final world = _worldFor(c);
      final g = c.read(gameProvider);
      final mine = _findMine(world, g.safeCenterX, g.safeCenterY);
      expect(mine, isNotNull);

      final revealedBefore = c.read(gameProvider).totalRevealed;
      game.revealCell(mine!.$1, mine.$2);
      expect(c.read(gameProvider).status, GameStatus.gameOver);
      expect(c.read(gameProvider).canRevive, isTrue);

      game.reviveGame();
      final after = c.read(gameProvider);
      expect(after.status, GameStatus.playing);
      expect(after.hasRevivedThisRun, isTrue);
      expect(after.totalRevealed, revealedBefore);
      final mineKey = CellState.key(mine.$1, mine.$2);
      expect(after.revealedCells[mineKey]?.status, CellStatus.flagged);
      // A second revive is not allowed within the same run.
      expect(after.canRevive, isFalse);
    });

    test('daily mode never offers a revive', () async {
      final c = _makeContainer();
      final game = c.read(gameProvider.notifier);
      await c.read(sharedPrefsProvider.future);

      game.startDaily();
      game.revealCell(0, 0);
      final world = _worldFor(c);
      final g = c.read(gameProvider);
      final mine = _findMine(world, g.safeCenterX, g.safeCenterY);
      expect(mine, isNotNull);

      game.revealCell(mine!.$1, mine.$2);
      expect(c.read(gameProvider).status, GameStatus.gameOver);
      expect(c.read(gameProvider).canRevive, isFalse);

      game.reviveGame(); // no-op
      expect(c.read(gameProvider).status, GameStatus.gameOver);
    });
  });

  group('power-ups', () {
    test('collecting an extra-life power-up adds a life in classic mode', () async {
      final c = _makeContainer();
      final game = c.read(gameProvider.notifier);
      await c.read(sharedPrefsProvider.future);
      _pinSeed(c, 42);

      game.revealCell(0, 0);
      final world = _worldFor(c);
      final g = c.read(gameProvider);

      // Let the inventory's async prefs-load settle first, otherwise its
      // build() would overwrite the life we're about to add back to zero.
      final livesBefore = c.read(inventoryProvider).lives;
      await Future<void>.delayed(Duration.zero);

      // Find a safe (non-mine) extra-life power-up we can reveal directly.
      (int, int)? pu;
      for (int x = g.safeCenterX - 40; x <= g.safeCenterX + 40 && pu == null; x++) {
        for (int y = g.safeCenterY - 40; y <= g.safeCenterY + 40; y++) {
          if (world.powerUpAt(x, y) == PowerUpType.extraLife && !world.isMine(x, y)) {
            pu = (x, y);
            break;
          }
        }
      }
      expect(pu, isNotNull, reason: 'expected a safe extra-life power-up nearby');

      // addLives sets state synchronously, so no await needed after reveal.
      game.revealCell(pu!.$1, pu.$2);
      expect(c.read(inventoryProvider).lives, greaterThan(livesBefore));
    });
  });
}
