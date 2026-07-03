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

  bool get isPlaying => status == GameStatus.playing;
  bool get isGameOver => status == GameStatus.gameOver;

  GameState copyWith({
    int? seed,
    GameStatus? status,
    Map<String, CellState>? revealedCells,
    int? totalRevealed,
    int? safeCenterX,
    int? safeCenterY,
  }) =>
      GameState(
        seed: seed ?? this.seed,
        status: status ?? this.status,
        revealedCells: revealedCells ?? this.revealedCells,
        totalRevealed: totalRevealed ?? this.totalRevealed,
        safeCenterX: safeCenterX ?? this.safeCenterX,
        safeCenterY: safeCenterY ?? this.safeCenterY,
      );
}
