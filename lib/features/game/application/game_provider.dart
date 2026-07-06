import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../domain/cell_state.dart';
import '../domain/game_state.dart';
import '../domain/world_generator.dart';
import 'save_game_provider.dart';
import 'score_provider.dart';

/// Provides the current game state and exposes actions for revealing cells.
final gameProvider = StateNotifierProvider<GameNotifier, GameState>((ref) {
  return GameNotifier(ref);
});

/// Provides the world generator for the current game.
///
/// Derived from [gameProvider]'s seed and safe center. [GameNotifier] holds
/// its own internal [WorldGenerator] to avoid a circular dependency.
final worldGeneratorProvider = Provider<WorldGenerator>((ref) {
  final game = ref.watch(gameProvider);
  return WorldGenerator(
    game.seed,
    safeCenterX: game.safeCenterX,
    safeCenterY: game.safeCenterY,
  );
});

class GameNotifier extends StateNotifier<GameState> {
  GameNotifier._(this._ref, int seed)
      : _world = WorldGenerator(seed),
        super(GameState(seed: seed));

  factory GameNotifier(Ref ref) {
    final seed = DateTime.now().millisecondsSinceEpoch;
    return GameNotifier._(ref, seed);
  }

  final Ref _ref;

  /// Internal world generator — NOT read from worldGeneratorProvider
  /// to avoid a circular dependency.
  WorldGenerator _world;

  // ─────────────────────────────────────────────────────────────
  //  Public actions
  // ─────────────────────────────────────────────────────────────

  /// Reveal a cell at (x, y).
  ///
  /// On the very first reveal of a new game, the safe zone is centered
  /// on the tapped cell and automatically flood-filled so the player
  /// always starts with a visible area around where they tapped.
  ///
  /// If the cell is already revealed with a number, a chord reveal is
  /// attempted instead.
  void revealCell(int x, int y) {
    if (!state.isPlaying) return;

    // --- First reveal: center safe zone on the tapped cell ---
    if (state.totalRevealed == 0) {
      _revealSafeZone(x, y);
      return; // The tapped cell is included in the safe zone flood fill
    }

    final key = CellState.key(x, y);
    final existing = state.revealedCells[key];

    // --- Chord reveal on already-revealed numbered cell ---
    if (existing != null &&
        existing.status == CellStatus.revealed &&
        existing.adjacentMines > 0) {
      _chordReveal(x, y, existing.adjacentMines);
      return;
    }

    // Skip if already revealed or is a mine
    if (existing != null &&
        (existing.status == CellStatus.revealed ||
         existing.status == CellStatus.mine)) {
      return;
    }

    // Skip flagged cells — must unflag first
    if (existing != null && existing.status == CellStatus.flagged) return;

    final cell = _world.generateCell(x, y);

    if (cell.isMine) {
      _triggerGameOver(cell);
      return;
    }

    // Reveal this cell (and flood fill if zero adjacent mines)
    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];

    if (cell.adjacentMines == 0) {
      _floodFill(x, y, newCells, revealed);
    } else {
      newCells[key] = cell.reveal();
      revealed.add(RevealedCellInfo(
        x: x,
        y: y,
        adjacentMines: cell.adjacentMines,
      ));
    }

    state = state.copyWith(
      revealedCells: newCells,
      totalRevealed: state.totalRevealed + revealed.length,
    );

    if (revealed.isNotEmpty) {
      _ref.read(scoreProvider.notifier).onCellsRevealed(revealed);
    }
  }

  /// Toggle flag on a hidden cell.
  void toggleFlag(int x, int y) {
    if (!state.isPlaying) return;

    final key = CellState.key(x, y);
    final existing = state.revealedCells[key];

    // Can only flag hidden cells or unflag flagged cells
    if (existing != null && existing.status == CellStatus.revealed) return;
    if (existing != null && existing.status == CellStatus.mine) return;

    if (existing != null && existing.status == CellStatus.flagged) {
      final newCells = Map<String, CellState>.from(state.revealedCells);
      newCells.remove(key);
      state = state.copyWith(revealedCells: newCells);
      return;
    }

    final cell = _world.generateCell(x, y);
    final newCells = Map<String, CellState>.from(state.revealedCells);
    newCells[key] = cell.copyWith(status: CellStatus.flagged);
    state = state.copyWith(revealedCells: newCells);
  }

  /// Restart the game with a new seed.
  void restart() {
    final newSeed = DateTime.now().millisecondsSinceEpoch;
    _world = WorldGenerator(newSeed);
    state = GameState(seed: newSeed);
    _ref.read(scoreProvider.notifier).reset();
    _ref.read(saveGameProvider.notifier).clear();
  }

  /// Load a previously saved game state.
  void loadState(GameState savedState) {
    _world = WorldGenerator(
      savedState.seed,
      safeCenterX: savedState.safeCenterX,
      safeCenterY: savedState.safeCenterY,
    );
    state = savedState;
  }

  // ─────────────────────────────────────────────────────────────
  //  First reveal: auto-reveal safe zone
  // ─────────────────────────────────────────────────────────────

  /// Center the safe zone on (x, y), rebuild the world generator,
  /// then flood-fill from that position. The 3x3 area around (x, y)
  /// is guaranteed mine-free, and any adjacent empty cells also expand
  /// up to the flood fill limit.
  ///
  /// No score is awarded for the initial safe zone reveal.
  void _revealSafeZone(int x, int y) {
    // Rebuild world generator with safe zone centered on the tapped cell
    _world = _world.withSafeCenter(x, y);

    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];
    _floodFill(x, y, newCells, revealed);

    state = state.copyWith(
      revealedCells: newCells,
      totalRevealed: state.totalRevealed + revealed.length,
      safeCenterX: x,
      safeCenterY: y,
    );
    // No score for the initial safe zone — it's free.
  }

  // ─────────────────────────────────────────────────────────────
  //  Chord reveal
  // ─────────────────────────────────────────────────────────────

  /// When a revealed numbered cell is tapped and adjacent flag count
  /// matches its number, reveal all non-flagged hidden neighbors.
  void _chordReveal(int x, int y, int requiredFlags) {
    int flagCount = 0;
    for (final (dx, dy) in kNeighborOffsets) {
      final nKey = CellState.key(x + dx, y + dy);
      final neighbor = state.revealedCells[nKey];
      if (neighbor?.status == CellStatus.flagged) flagCount++;
    }

    if (flagCount != requiredFlags) return;

    // Collect non-flagged, non-revealed neighbors
    final toReveal = <(int, int)>[];
    for (final (dx, dy) in kNeighborOffsets) {
      final nx = x + dx;
      final ny = y + dy;
      final nKey = CellState.key(nx, ny);
      final neighbor = state.revealedCells[nKey];
      if (neighbor?.status == CellStatus.revealed ||
          neighbor?.status == CellStatus.mine ||
          neighbor?.status == CellStatus.flagged) {
        continue;
      }
      toReveal.add((nx, ny));
    }

    if (toReveal.isEmpty) return;

    // Check for mines first
    for (final (nx, ny) in toReveal) {
      if (_world.isMine(nx, ny)) {
        _triggerGameOver(_world.generateCell(nx, ny));
        return;
      }
    }

    // All safe — reveal them
    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];

    for (final (nx, ny) in toReveal) {
      final cell = _world.generateCell(nx, ny);
      if (cell.adjacentMines == 0) {
        _floodFill(nx, ny, newCells, revealed);
      } else {
        final nKey = CellState.key(nx, ny);
        if (newCells[nKey]?.status != CellStatus.revealed) {
          newCells[nKey] = cell.reveal();
          revealed.add(RevealedCellInfo(
            x: nx,
            y: ny,
            adjacentMines: cell.adjacentMines,
          ));
        }
      }
    }

    if (revealed.isNotEmpty) {
      state = state.copyWith(
        revealedCells: newCells,
        totalRevealed: state.totalRevealed + revealed.length,
      );

      _ref.read(scoreProvider.notifier).onCellsRevealed(revealed);
    }
  }

  // ─────────────────────────────────────────────────────────────
  //  Flood fill
  // ─────────────────────────────────────────────────────────────

  /// BFS flood-fill for cells with zero adjacent mines.
  /// Populates [cells] map and appends to [revealed] list for scoring.
  void _floodFill(
    int startX,
    int startY,
    Map<String, CellState> cells,
    List<RevealedCellInfo> revealed,
  ) {
    final queue = <(int, int)>[(startX, startY)];

    while (queue.isNotEmpty) {
      final (x, y) = queue.removeLast();
      final key = CellState.key(x, y);

      if (cells[key]?.status == CellStatus.revealed) continue;

      final cell = _world.generateCell(x, y);
      if (cell.isMine) continue;

      cells[key] = cell.reveal();
      revealed.add(RevealedCellInfo(
        x: x,
        y: y,
        adjacentMines: cell.adjacentMines,
      ));

      if (cell.adjacentMines == 0) {
        for (final (dx, dy) in kNeighborOffsets) {
          final nx = x + dx;
          final ny = y + dy;
          final nKey = CellState.key(nx, ny);
          if (cells[nKey]?.status != CellStatus.revealed) {
            queue.add((nx, ny));
          }
        }
      }
    }
  }

  // ─────────────────────────────────────────────────────────────
  //  Game over
  // ─────────────────────────────────────────────────────────────

  void _triggerGameOver(CellState mineCell) {
    // Count correctly placed flags from the original state, before the
    // blast radius reveal overwrites flagged statuses to mine.
    int correctFlags = 0;
    for (final cell in state.revealedCells.values) {
      if (cell.status == CellStatus.flagged && cell.isMine) {
        correctFlags++;
      }
    }

    final newCells = Map<String, CellState>.from(state.revealedCells);

    newCells[mineCell.cellKey] = mineCell.reveal();

    const revealRadius = 4;
    for (int dx = -revealRadius; dx <= revealRadius; dx++) {
      for (int dy = -revealRadius; dy <= revealRadius; dy++) {
        final nx = mineCell.x + dx;
        final ny = mineCell.y + dy;
        if (_world.isMine(nx, ny)) {
          final key = CellState.key(nx, ny);
          newCells[key] = _world.generateCell(nx, ny).reveal();
        }
      }
    }

    // Award flag bonus before game over so it's included in final score.
    if (correctFlags > 0) {
      _ref.read(scoreProvider.notifier).awardFlagBonus(correctFlags);
    }

    state = state.copyWith(
      status: GameStatus.gameOver,
      revealedCells: newCells,
    );

    // Clear any saved game — this run is over.
    _ref.read(saveGameProvider.notifier).clear();
  }
}
