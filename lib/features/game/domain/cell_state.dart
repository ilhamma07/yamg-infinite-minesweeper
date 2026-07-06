/// Represents the visual/logical state of a single cell.
enum CellStatus {
  /// Cell has not been revealed.
  hidden,

  /// Cell has been revealed (safe).
  revealed,

  /// Cell was revealed and is a mine (game over trigger).
  mine,

  /// Cell is flagged by the player.
  flagged,
}

/// Immutable state for a single grid cell.
class CellState {
  const CellState({
    required this.x,
    required this.y,
    this.status = CellStatus.hidden,
    this.adjacentMines = 0,
    this.isMine = false,
  });

  final int x;
  final int y;
  final CellStatus status;
  final int adjacentMines;
  final bool isMine;

  /// Create a revealed copy of this cell.
  CellState reveal() => CellState(
        x: x,
        y: y,
        status: isMine ? CellStatus.mine : CellStatus.revealed,
        adjacentMines: adjacentMines,
        isMine: isMine,
      );

  /// Create a flagged copy of this cell.
  CellState toggleFlag() => CellState(
        x: x,
        y: y,
        status: status == CellStatus.flagged ? CellStatus.hidden : CellStatus.flagged,
        adjacentMines: adjacentMines,
        isMine: isMine,
      );

  CellState copyWith({
    CellStatus? status,
    int? adjacentMines,
  }) =>
      CellState(
        x: x,
        y: y,
        status: status ?? this.status,
        adjacentMines: adjacentMines ?? this.adjacentMines,
        isMine: isMine,
      );

  /// Unique key for storing in maps.
  static String key(int x, int y) => '$x,$y';
  String get cellKey => key(x, y);

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        's': status.index,
        'a': adjacentMines,
        'm': isMine,
      };

  factory CellState.fromJson(Map<String, dynamic> json) => CellState(
        x: json['x'] as int,
        y: json['y'] as int,
        status: CellStatus.values[json['s'] as int],
        adjacentMines: json['a'] as int,
        isMine: json['m'] as bool,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CellState &&
          x == other.x &&
          y == other.y &&
          status == other.status &&
          adjacentMines == other.adjacentMines &&
          isMine == other.isMine;

  @override
  int get hashCode => Object.hash(x, y, status, adjacentMines, isMine);
}
