import 'dart:convert';

import 'cell_state.dart';

/// Overall game status.
enum GameStatus {
  playing,
  gameOver,
}

/// Immutable top-level game state.
class GameState {
  const GameState({
    required this.seed,
    this.status = GameStatus.playing,
    this.revealedCells = const {},
    this.totalRevealed = 0,
    this.safeCenterX = 0,
    this.safeCenterY = 0,
    this.doubleScoreLeft = 0,
    this.collectedPowerUps = const {},
    this.lifeSavedCount = 0,
  });

  /// Seed for deterministic procedural generation.
  final int seed;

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

  bool get isPlaying => status == GameStatus.playing;
  bool get isGameOver => status == GameStatus.gameOver;

  /// Whether the game has been started (at least one cell revealed).
  bool get hasStarted => totalRevealed > 0;

  /// Whether double score is currently active.
  bool get isDoubleScoreActive => doubleScoreLeft > 0;

  GameState copyWith({
    int? seed,
    GameStatus? status,
    Map<String, CellState>? revealedCells,
    int? totalRevealed,
    int? safeCenterX,
    int? safeCenterY,
    int? doubleScoreLeft,
    Set<String>? collectedPowerUps,
    int? lifeSavedCount,
  }) =>
      GameState(
        seed: seed ?? this.seed,
        status: status ?? this.status,
        revealedCells: revealedCells ?? this.revealedCells,
        totalRevealed: totalRevealed ?? this.totalRevealed,
        safeCenterX: safeCenterX ?? this.safeCenterX,
        safeCenterY: safeCenterY ?? this.safeCenterY,
        doubleScoreLeft: doubleScoreLeft ?? this.doubleScoreLeft,
        collectedPowerUps: collectedPowerUps ?? this.collectedPowerUps,
        lifeSavedCount: lifeSavedCount ?? this.lifeSavedCount,
      );

  String toJson() {
    final cellList = revealedCells.values.map((c) => c.toJson()).toList();
    return jsonEncode({
      'seed': seed,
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
      status: GameStatus.values[json['status'] as int],
      revealedCells: cells,
      totalRevealed: json['totalRevealed'] as int,
      safeCenterX: json['safeCenterX'] as int,
      safeCenterY: json['safeCenterY'] as int,
      doubleScoreLeft: (json['doubleScoreLeft'] as int?) ?? 0,
      collectedPowerUps:
          collected?.map((e) => e as String).toSet() ?? const {},
    );
  }
}
