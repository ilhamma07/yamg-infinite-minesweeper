import 'dart:convert';

import 'cell_state.dart';

/// Overall game status.
enum GameStatus { playing, gameOver }

/// Game mode.
enum GameMode { classic, daily }

/// Immutable top-level game state.
class GameState {
  const GameState({
    required this.seed,
    this.mode = GameMode.classic,
    this.status = GameStatus.playing,
    this.revealedCells = const {},
    this.totalRevealed = 0,
    this.safeCenterX = 0,
    this.safeCenterY = 0,
    this.doubleScoreLeft = 0,
    this.collectedPowerUps = const {},
    this.lifeSavedCount = 0,
    this.hasRevivedThisRun = false,
    this.preReviveCells,
    this.gameOverMineCell,
  });

  /// Seed for deterministic procedural generation.
  final int seed;

  /// Game mode (classic or daily challenge).
  final GameMode mode;

  /// Current game status.
  final GameStatus status;

  /// Map of all revealed/flagged cells by key "x,y".
  final Map<String, CellState> revealedCells;

  /// Total number of revealed cells (for quick access).
  final int totalRevealed;

  /// Safe zone center X (set on first reveal).
  final int safeCenterX;

  /// Safe zone center Y (set on first reveal).
  final int safeCenterY;

  /// Number of reveal actions left with double score active.
  final int doubleScoreLeft;

  /// Set of cell keys where a power-up was already collected,
  /// so it won't be shown or collected again.
  final Set<String> collectedPowerUps;

  /// Transient counter incremented each time a life saves the player.
  /// Not serialized — used only to trigger UI notifications.
  final int lifeSavedCount;

  /// Whether this run has already been revived via a rewarded ad.
  /// Only one ad-revive is allowed per run. Not serialized.
  final bool hasRevivedThisRun;

  /// Snapshot of revealed cells taken right before game over, so an
  /// ad-revive can restore the board to its pre-blast state. Not serialized.
  final Map<String, CellState>? preReviveCells;

  /// The mine cell that triggered game over, flagged on revive so the
  /// player can see it. Not serialized.
  final CellState? gameOverMineCell;

  /// Whether an ad-revive is still possible for the current game over.
  bool get canRevive =>
      isGameOver && !isDaily && !hasRevivedThisRun && preReviveCells != null;

  bool get isPlaying => status == GameStatus.playing;
  bool get isGameOver => status == GameStatus.gameOver;

  /// Whether the game has been started (at least one cell revealed).
  bool get hasStarted => totalRevealed > 0;

  /// Whether double score is currently active.
  bool get isDoubleScoreActive => doubleScoreLeft > 0;

  /// Whether this is a daily challenge game.
  bool get isDaily => mode == GameMode.daily;

  GameState copyWith({
    int? seed,
    GameMode? mode,
    GameStatus? status,
    Map<String, CellState>? revealedCells,
    int? totalRevealed,
    int? safeCenterX,
    int? safeCenterY,
    int? doubleScoreLeft,
    Set<String>? collectedPowerUps,
    int? lifeSavedCount,
    bool? hasRevivedThisRun,
    Map<String, CellState>? preReviveCells,
    CellState? gameOverMineCell,
    bool clearRevive = false,
  }) => GameState(
    seed: seed ?? this.seed,
    mode: mode ?? this.mode,
    status: status ?? this.status,
    revealedCells: revealedCells ?? this.revealedCells,
    totalRevealed: totalRevealed ?? this.totalRevealed,
    safeCenterX: safeCenterX ?? this.safeCenterX,
    safeCenterY: safeCenterY ?? this.safeCenterY,
    doubleScoreLeft: doubleScoreLeft ?? this.doubleScoreLeft,
    collectedPowerUps: collectedPowerUps ?? this.collectedPowerUps,
    lifeSavedCount: lifeSavedCount ?? this.lifeSavedCount,
    hasRevivedThisRun: hasRevivedThisRun ?? this.hasRevivedThisRun,
    preReviveCells: clearRevive ? null : (preReviveCells ?? this.preReviveCells),
    gameOverMineCell: clearRevive ? null : (gameOverMineCell ?? this.gameOverMineCell),
  );

  String toJson() {
    final cellList = revealedCells.values.map((c) => c.toJson()).toList();
    return jsonEncode({
      'seed': seed,
      'mode': mode.index,
      'status': status.index,
      'cells': cellList,
      'totalRevealed': totalRevealed,
      'safeCenterX': safeCenterX,
      'safeCenterY': safeCenterY,
      'doubleScoreLeft': doubleScoreLeft,
      'collectedPowerUps': collectedPowerUps.toList(),
    });
  }

  factory GameState.fromJson(String jsonStr) {
    final json = jsonDecode(jsonStr) as Map<String, dynamic>;
    final cellList = (json['cells'] as List)
        .map((e) => CellState.fromJson(e as Map<String, dynamic>))
        .toList();
    final cells = {for (final c in cellList) c.cellKey: c};
    final collected = json['collectedPowerUps'] as List?;
    return GameState(
      seed: json['seed'] as int,
      mode: GameMode.values[(json['mode'] as int?) ?? 0],
      status: GameStatus.values[json['status'] as int],
      revealedCells: cells,
      totalRevealed: json['totalRevealed'] as int,
      safeCenterX: json['safeCenterX'] as int,
      safeCenterY: json['safeCenterY'] as int,
      doubleScoreLeft: (json['doubleScoreLeft'] as int?) ?? 0,
      collectedPowerUps: collected?.map((e) => e as String).toSet() ?? const {},
    );
  }
}
