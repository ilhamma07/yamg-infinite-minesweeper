import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../domain/cell_state.dart';
import '../domain/game_state.dart';
import '../domain/power_up.dart';
import '../domain/world_generator.dart';
import '../../daily/application/daily_history_provider.dart';
import '../../settings/application/feedback_provider.dart';
import 'camera_provider.dart';
import 'inventory_provider.dart';
import 'save_game_provider.dart';
import 'score_provider.dart';

/// Provides the current game state and exposes actions for revealing cells.
final gameProvider = NotifierProvider<GameNotifier, GameState>(GameNotifier.new);

/// Provides the world generator for the current game.
///
/// Derived from [gameProvider]'s seed and safe center. [GameNotifier] holds
/// its own internal [WorldGenerator] to avoid a circular dependency.
final worldGeneratorProvider = Provider<WorldGenerator>((ref) {
  final game = ref.watch(gameProvider);
  return WorldGenerator(game.seed, safeCenterX: game.safeCenterX, safeCenterY: game.safeCenterY);
});

class GameNotifier extends Notifier<GameState> {
  /// Internal world generator — NOT read from worldGeneratorProvider
  /// to avoid a circular dependency.
  late WorldGenerator _world;

  /// Reveal actions since the last autosave. Play only persists on pause /
  /// app-background; this adds a periodic save so a hard crash mid-run loses
  /// at most [_autosaveEvery] reveals instead of the whole game.
  int _revealsSinceSave = 0;
  static const int _autosaveEvery = 25;

  /// Frontier cells whose flood-fill expansion was deferred because a batch
  /// hit [kMaxFloodFillCells]. Drained across event-loop turns by
  /// [_drainFrontier] so a large open region opens itself over successive
  /// frames — no player re-tap needed. Each batch stays capped so no single
  /// frame pays the full cost.
  final List<(int, int)> _pendingFrontier = [];
  bool _drainScheduled = false;
  bool _disposed = false;

  /// Per-batch reveal budget. Defaults to [kMaxFloodFillCells]; overridable
  /// in tests to force the multi-batch drain path (real games rarely reach
  /// the cap because mine density keeps open regions small).
  @visibleForTesting
  int batchCap = kMaxFloodFillCells;

  @override
  GameState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _pendingFrontier.clear();
    });
    final seed = DateTime.now().millisecondsSinceEpoch;
    _world = WorldGenerator(seed);
    return GameState(seed: seed);
  }

  // ─────────────────────────────────────────────────────────────
  //  Shared helpers for power-up collection and scoring
  // ─────────────────────────────────────────────────────────────

  /// Collect power-ups from newly revealed cells and return updated tallies.
  /// Hints and lives are routed to the persistent [inventoryProvider].
  /// Skipped entirely in daily mode.
  ({int doubleLeft, Set<String> collected}) _collectPowerUps(
    List<RevealedCellInfo> revealed, {
    required int doubleLeft,
    required Set<String> collected,
  }) {
    if (state.isDaily) return (doubleLeft: doubleLeft, collected: collected);
    final newCollected = Set<String>.from(collected);
    int addedHints = 0;
    int addedLives = 0;
    for (final info in revealed) {
      final cellKey = CellState.key(info.x, info.y);
      if (!newCollected.contains(cellKey)) {
        final pu = _world.powerUpAt(info.x, info.y);
        if (pu != null) {
          newCollected.add(cellKey);
          switch (pu) {
            case PowerUpType.hint:
              addedHints++;
            case PowerUpType.extraLife:
              addedLives++;
            case PowerUpType.doubleScore:
              doubleLeft += kDoubleScoreDuration;
          }
        }
      }
    }
    // Persist hint/life gains to inventory
    if (addedHints > 0) {
      ref.read(inventoryProvider.notifier).addHints(addedHints);
    }
    if (addedLives > 0) {
      ref.read(inventoryProvider.notifier).addLives(addedLives);
    }
    if (newCollected.length > collected.length) {
      ref.read(feedbackProvider).fire(FeedbackEvent.powerUp);
    }
    return (doubleLeft: doubleLeft, collected: newCollected);
  }

  /// Collect a power-up from a single cell (used by flagging and life-save).
  /// Returns updated (doubleLeft, collected) like [_collectPowerUps].
  /// Skipped entirely in daily mode.
  ({int doubleLeft, Set<String> collected}) _collectSinglePowerUp(
    int x, int y, {
    required int doubleLeft,
    required Set<String> collected,
  }) {
    if (state.isDaily) return (doubleLeft: doubleLeft, collected: collected);
    final cellKey = CellState.key(x, y);
    if (collected.contains(cellKey)) {
      return (doubleLeft: doubleLeft, collected: collected);
    }
    final pu = _world.powerUpAt(x, y);
    if (pu == null) {
      return (doubleLeft: doubleLeft, collected: collected);
    }
    final newCollected = Set<String>.from(collected)..add(cellKey);
    switch (pu) {
      case PowerUpType.hint:
        ref.read(inventoryProvider.notifier).addHints(1);
      case PowerUpType.extraLife:
        ref.read(inventoryProvider.notifier).addLives(1);
      case PowerUpType.doubleScore:
        doubleLeft += kDoubleScoreDuration;
    }
    ref.read(feedbackProvider).fire(FeedbackEvent.powerUp);
    return (doubleLeft: doubleLeft, collected: newCollected);
  }

  /// Apply scoring for revealed cells and decrement double-score counter.
  /// Must be called AFTER state has been updated with new power-up tallies.
  void _applyRevealScoring(List<RevealedCellInfo> revealed) {
    if (revealed.isEmpty) return;
    ref
        .read(scoreProvider.notifier)
        .onCellsRevealed(revealed, doubleScore: state.isDoubleScoreActive);
    if (state.doubleScoreLeft > 0) {
      state = state.copyWith(doubleScoreLeft: state.doubleScoreLeft - 1);
    }
  }

  /// Persist the run every [_autosaveEvery] reveal actions so a hard crash
  /// doesn't discard the whole game. Best-effort; the pause and app-background
  /// saves remain the primary persistence paths.
  void _maybeAutosave() {
    if (!state.hasStarted) return;
    if (++_revealsSinceSave < _autosaveEvery) return;
    _revealsSinceSave = 0;
    final score = ref.read(scoreProvider);
    final camera = ref.read(cameraProvider);
    if (state.isDaily) {
      ref.read(dailySaveProvider.notifier).save(game: state, score: score, camera: camera);
    } else {
      ref.read(saveGameProvider.notifier).save(game: state, score: score, camera: camera);
    }
  }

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
    if (existing != null && existing.status == CellStatus.revealed && existing.adjacentMines > 0) {
      _chordReveal(x, y, existing.adjacentMines);
      return;
    }

    // Skip if already revealed or is a mine
    if (existing != null &&
        (existing.status == CellStatus.revealed || existing.status == CellStatus.mine)) {
      return;
    }

    // Skip flagged cells — must unflag first
    if (existing != null && existing.status == CellStatus.flagged) return;

    final cell = _world.generateCell(x, y);

    if (cell.isMine) {
      // Daily mode: no lives, always game over
      if (state.isDaily) {
        _triggerGameOver(cell);
        return;
      }
      // Use extra life if available
      final inv = ref.read(inventoryProvider);
      if (inv.lives > 0) {
        _consumeLife(cell);
      } else {
        _triggerGameOver(cell);
      }
      return;
    }

    // Reveal this cell (and flood fill if zero adjacent mines)
    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];

    if (cell.adjacentMines == 0) {
      _floodFill(x, y, newCells, revealed);
    } else {
      newCells[key] = cell.reveal();
      revealed.add(RevealedCellInfo(x: x, y: y, adjacentMines: cell.adjacentMines));
    }

    // Collect power-ups from newly revealed cells
    final pu = _collectPowerUps(
      revealed,
      doubleLeft: state.doubleScoreLeft,
      collected: state.collectedPowerUps,
    );

    state = state.copyWith(
      revealedCells: newCells,
      totalRevealed: state.totalRevealed + revealed.length,
      doubleScoreLeft: pu.doubleLeft,
      collectedPowerUps: pu.collected,
    );

    _applyRevealScoring(revealed);
    ref.read(feedbackProvider).fire(FeedbackEvent.reveal);
    _maybeAutosave();
  }

  /// Toggle flag on a hidden cell.
  /// When flagging a cell adjacent to a revealed numbered tile, any
  /// power-up on that cell is collected — this lets players obtain
  /// power-ups that sit on mine tiles without triggering game over.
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
      ref.read(feedbackProvider).fire(FeedbackEvent.flag);
      return;
    }

    final cell = _world.generateCell(x, y);
    final newCells = Map<String, CellState>.from(state.revealedCells);
    newCells[key] = cell.copyWith(status: CellStatus.flagged);

    // Collect power-up when flagging next to a revealed numbered tile.
    var doubleLeft = state.doubleScoreLeft;
    var collected = state.collectedPowerUps;
    if (_isAdjacentToRevealedNumber(x, y)) {
      final pu = _collectSinglePowerUp(
        x, y,
        doubleLeft: doubleLeft,
        collected: collected,
      );
      doubleLeft = pu.doubleLeft;
      collected = pu.collected;
    }

    state = state.copyWith(
      revealedCells: newCells,
      doubleScoreLeft: doubleLeft,
      collectedPowerUps: collected,
    );
    ref.read(feedbackProvider).fire(FeedbackEvent.flag);
  }

  /// Restart the game with a new seed.
  void restart() {
    final newSeed = DateTime.now().millisecondsSinceEpoch;
    _world = WorldGenerator(newSeed);
    state = GameState(seed: newSeed);
    _revealsSinceSave = 0;
    _pendingFrontier.clear();
    ref.read(scoreProvider.notifier).reset();
    ref.read(saveGameProvider.notifier).clear();
  }

  /// Start a daily challenge game. Same seed for everyone on the same day.
  void startDaily() {
    final now = DateTime.now().toUtc();
    // ponytail: date-based seed — same for all users on the same UTC day
    final dailySeed = now.year * 10000 + now.month * 100 + now.day;
    _world = WorldGenerator(dailySeed);
    state = GameState(seed: dailySeed, mode: GameMode.daily);
    _revealsSinceSave = 0;
    _pendingFrontier.clear();
    ref.read(scoreProvider.notifier).reset();
    ref.read(saveGameProvider.notifier).clear();
    ref.read(dailyHistoryProvider.notifier).recordPlay();
  }

  /// Load a previously saved game state.
  void loadState(GameState savedState) {
    _world = WorldGenerator(
      savedState.seed,
      safeCenterX: savedState.safeCenterX,
      safeCenterY: savedState.safeCenterY,
    );
    _pendingFrontier.clear();
    state = savedState;
  }

  /// Use a hint power-up: reveal a random safe hidden neighbor of any
  /// revealed cell at the frontier. Returns the hinted cell coordinates,
  /// or null if no hint was available.
  (int, int)? useHint() {
    if (state.isDaily) return null; // No hints in daily mode
    final inv = ref.read(inventoryProvider);
    if (!state.isPlaying || inv.hints <= 0) return null;

    // Find all hidden cells adjacent to revealed cells that are safe
    final candidates = <(int, int)>[];
    final seen = <String>{};

    for (final cell in state.revealedCells.values) {
      if (cell.status != CellStatus.revealed) continue;
      for (final (dx, dy) in kNeighborOffsets) {
        final nx = cell.x + dx;
        final ny = cell.y + dy;
        final nKey = CellState.key(nx, ny);
        if (seen.contains(nKey)) continue;
        seen.add(nKey);
        if (state.revealedCells.containsKey(nKey)) continue;
        if (!_world.isMine(nx, ny)) {
          candidates.add((nx, ny));
        }
      }
    }

    if (candidates.isEmpty) return null;

    // Pick a well-distributed candidate using the world hash
    final idx = _world.hash(state.totalRevealed, candidates.length) % candidates.length;
    final (hx, hy) = candidates[idx];

    // Reveal the hinted cell
    final hintCell = _world.generateCell(hx, hy);
    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];

    if (hintCell.adjacentMines == 0) {
      _floodFill(hx, hy, newCells, revealed);
    } else {
      newCells[CellState.key(hx, hy)] = hintCell.reveal();
      revealed.add(RevealedCellInfo(x: hx, y: hy, adjacentMines: hintCell.adjacentMines));
    }

    // Collect power-ups from revealed cells and consume one hint
    ref.read(inventoryProvider.notifier).useHint();
    final pu = _collectPowerUps(
      revealed,
      doubleLeft: state.doubleScoreLeft,
      collected: state.collectedPowerUps,
    );

    state = state.copyWith(
      revealedCells: newCells,
      totalRevealed: state.totalRevealed + revealed.length,
      doubleScoreLeft: pu.doubleLeft,
      collectedPowerUps: pu.collected,
    );

    // No score awarded for hint-revealed cells

    return (hx, hy);
  }

  // ─────────────────────────────────────────────────────────────
  //  Extra life: survive a mine hit
  // ─────────────────────────────────────────────────────────────

  /// Consume one life and flag the mine cell instead of ending the game.
  /// If the mine cell has a power-up, collect it as a reward for surviving.
  void _consumeLife(CellState mineCell) {
    ref.read(inventoryProvider.notifier).useLife();
    final newCells = Map<String, CellState>.from(state.revealedCells);
    // Auto-flag the mine so the player can see it
    newCells[mineCell.cellKey] = mineCell.copyWith(status: CellStatus.flagged);

    // Collect power-up on this mine cell (if any) as reward for surviving
    final pu = _collectSinglePowerUp(
      mineCell.x, mineCell.y,
      doubleLeft: state.doubleScoreLeft,
      collected: state.collectedPowerUps,
    );

    state = state.copyWith(
      revealedCells: newCells,
      lifeSavedCount: state.lifeSavedCount + 1,
      doubleScoreLeft: pu.doubleLeft,
      collectedPowerUps: pu.collected,
    );
    ref.read(feedbackProvider).fire(FeedbackEvent.lifeSaved);
  }

  // ─────────────────────────────────────────────────────────────
  //  First reveal: auto-reveal safe zone
  // ─────────────────────────────────────────────────────────────

  /// Center the safe zone on (x, y), rebuild the world generator,
  /// then flood-fill from that position. The 3x3 area around (x, y)
  /// is guaranteed mine-free, and any adjacent empty cells also expand
  /// up to the flood fill limit.
  ///
  /// No score is awarded for the initial safe zone reveal, but power-ups
  /// are still collected (in the unlikely event flood fill reaches them).
  void _revealSafeZone(int x, int y) {
    // Rebuild world generator with safe zone centered on the tapped cell
    _world = _world.withSafeCenter(x, y);

    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];
    _floodFill(x, y, newCells, revealed);

    // Collect any power-ups reached by flood fill (no score awarded)
    final pu = _collectPowerUps(
      revealed,
      doubleLeft: state.doubleScoreLeft,
      collected: state.collectedPowerUps,
    );

    state = state.copyWith(
      revealedCells: newCells,
      totalRevealed: state.totalRevealed + revealed.length,
      safeCenterX: x,
      safeCenterY: y,
      doubleScoreLeft: pu.doubleLeft,
      collectedPowerUps: pu.collected,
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

    if (flagCount < requiredFlags) return;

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

    // Partition into mines and safe cells before iterating, to avoid
    // mutating the list during iteration.
    final mines = toReveal.where((c) => _world.isMine(c.$1, c.$2)).toList();
    final safe = toReveal.where((c) => !_world.isMine(c.$1, c.$2)).toList();

    // Handle mines — use lives if available, otherwise game over
    for (final (mx, my) in mines) {
      if (!state.isDaily) {
        final inv = ref.read(inventoryProvider);
        if (inv.lives > 0) {
          _consumeLife(_world.generateCell(mx, my));
          continue;
        }
      }
      _triggerGameOver(_world.generateCell(mx, my));
      return;
    }

    if (safe.isEmpty) return;

    // All remaining cells are safe — reveal them
    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];

    for (final (nx, ny) in safe) {
      final cell = _world.generateCell(nx, ny);
      if (cell.adjacentMines == 0) {
        _floodFill(nx, ny, newCells, revealed);
      } else {
        final nKey = CellState.key(nx, ny);
        if (newCells[nKey]?.status != CellStatus.revealed) {
          newCells[nKey] = cell.reveal();
          revealed.add(RevealedCellInfo(x: nx, y: ny, adjacentMines: cell.adjacentMines));
        }
      }
    }

    if (revealed.isNotEmpty) {
      final pu = _collectPowerUps(
        revealed,
        doubleLeft: state.doubleScoreLeft,
        collected: state.collectedPowerUps,
      );

      state = state.copyWith(
        revealedCells: newCells,
        totalRevealed: state.totalRevealed + revealed.length,
        doubleScoreLeft: pu.doubleLeft,
        collectedPowerUps: pu.collected,
      );

      _applyRevealScoring(revealed);
      ref.read(feedbackProvider).fire(FeedbackEvent.reveal);
      _maybeAutosave();
    }
  }

  // ─────────────────────────────────────────────────────────────
  //  Flood fill
  // ─────────────────────────────────────────────────────────────

  /// BFS flood-fill for cells with zero adjacent mines.
  /// Populates [cells] map and appends to [revealed] list for scoring.
  ///
  /// If the shared [revealed] list reaches [kMaxFloodFillCells] before the
  /// region is exhausted, the unprocessed frontier is stashed in
  /// [_pendingFrontier] and a drain is scheduled so the rest of the region
  /// opens on later event-loop turns instead of stranding cells behind a
  /// player re-tap.
  void _floodFill(
    int startX,
    int startY,
    Map<String, CellState> cells,
    List<RevealedCellInfo> revealed,
  ) {
    final queue = <(int, int)>[(startX, startY)];

    while (queue.isNotEmpty) {
      // ponytail: batchCap bounds one-tap frame cost + save-blob growth.
      // Leftover frontier isn't dropped — it's drained across turns below.
      if (revealed.length >= batchCap) {
        _pendingFrontier.addAll(queue);
        _scheduleDrain();
        return;
      }
      final (x, y) = queue.removeLast();
      final key = CellState.key(x, y);

      if (cells[key]?.status == CellStatus.revealed) continue;

      final cell = _world.generateCell(x, y);
      if (cell.isMine) continue;

      cells[key] = cell.reveal();
      revealed.add(RevealedCellInfo(x: x, y: y, adjacentMines: cell.adjacentMines));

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

  /// Schedule draining of [_pendingFrontier] on the next event-loop turn.
  ///
  /// Uses [Future] (an event-loop task), not [Future.microtask]: microtasks
  /// run to exhaustion before the engine renders, so chaining them would
  /// drain the whole frontier in one frame. A macrotask yields between
  /// batches, letting each batch paint before the next opens.
  void _scheduleDrain() {
    if (_drainScheduled) return;
    _drainScheduled = true;
    Future(_drainFrontier);
  }

  /// Reveal one capped batch from [_pendingFrontier], then reschedule until
  /// the frontier is empty. Bails if the run ended, was disposed, or paused
  /// so a background/game-over run stops expanding.
  void _drainFrontier() {
    _drainScheduled = false;
    if (_disposed || _pendingFrontier.isEmpty || !state.isPlaying) {
      _pendingFrontier.clear();
      return;
    }

    final newCells = Map<String, CellState>.from(state.revealedCells);
    final revealed = <RevealedCellInfo>[];

    // Move the current frontier into a fresh queue; _floodFill re-stashes
    // whatever it can't finish within this batch's cap.
    final queue = List<(int, int)>.from(_pendingFrontier);
    _pendingFrontier.clear();

    while (queue.isNotEmpty) {
      if (revealed.length >= batchCap) {
        _pendingFrontier.addAll(queue);
        _scheduleDrain();
        break;
      }
      final (x, y) = queue.removeLast();
      final key = CellState.key(x, y);
      if (newCells[key]?.status == CellStatus.revealed) continue;

      final cell = _world.generateCell(x, y);
      if (cell.isMine) continue;

      newCells[key] = cell.reveal();
      revealed.add(RevealedCellInfo(x: x, y: y, adjacentMines: cell.adjacentMines));

      if (cell.adjacentMines == 0) {
        for (final (dx, dy) in kNeighborOffsets) {
          final nKey = CellState.key(x + dx, y + dy);
          if (newCells[nKey]?.status != CellStatus.revealed) {
            queue.add((x + dx, y + dy));
          }
        }
      }
    }

    if (revealed.isEmpty) return;

    final pu = _collectPowerUps(
      revealed,
      doubleLeft: state.doubleScoreLeft,
      collected: state.collectedPowerUps,
    );

    state = state.copyWith(
      revealedCells: newCells,
      totalRevealed: state.totalRevealed + revealed.length,
      doubleScoreLeft: pu.doubleLeft,
      collectedPowerUps: pu.collected,
    );

    _applyRevealScoring(revealed);
    ref.read(feedbackProvider).fire(FeedbackEvent.reveal);
    _maybeAutosave();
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

    // Snapshot the board before the blast reveal so an ad-revive can
    // restore it. Only classic runs that haven't already revived qualify.
    final canOfferRevive = !state.isDaily && !state.hasRevivedThisRun;
    final preReviveCells = canOfferRevive
        ? Map<String, CellState>.from(state.revealedCells)
        : null;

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
      ref.read(scoreProvider.notifier).awardFlagBonus(correctFlags);
    }

    state = state.copyWith(
      status: GameStatus.gameOver,
      revealedCells: newCells,
      preReviveCells: preReviveCells,
      gameOverMineCell: canOfferRevive ? mineCell : null,
    );

    // Clear any saved game — this run is over.
    ref.read(saveGameProvider.notifier).clear();

    ref.read(feedbackProvider).fire(FeedbackEvent.gameOver);
  }

  /// Revive the current run after a game over (rewarded ad). Restores the
  /// board to its pre-blast state, flags the triggering mine, and resumes
  /// play. Only allowed once per run and never in daily mode.
  void reviveGame() {
    if (!state.canRevive) return;
    final mineCell = state.gameOverMineCell!;
    final restored = Map<String, CellState>.from(state.preReviveCells!);
    // Flag the mine that ended the run so the player can see it.
    restored[mineCell.cellKey] = mineCell.copyWith(status: CellStatus.flagged);

    // The flag bonus was awarded at game over for the overlay display;
    // reverse it so it isn't double-counted when the run finally ends.
    ref.read(scoreProvider.notifier).reverseFlagBonus();

    state = state.copyWith(
      status: GameStatus.playing,
      revealedCells: restored,
      hasRevivedThisRun: true,
      clearRevive: true,
    );
    // ponytail: no re-save here — normal play only persists on pause
    // (pause_menu_overlay), so a revived run follows the same rule.
  }

  /// Whether a cell has at least one adjacent revealed numbered tile.
  bool _isAdjacentToRevealedNumber(int x, int y) {
    for (final (dx, dy) in kNeighborOffsets) {
      final neighbor = state.revealedCells[CellState.key(x + dx, y + dy)];
      if (neighbor != null &&
          neighbor.status == CellStatus.revealed &&
          neighbor.adjacentMines > 0) {
        return true;
      }
    }
    return false;
  }
}
