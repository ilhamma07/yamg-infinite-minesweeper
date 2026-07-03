import 'package:flutter/material.dart';

import '../../../../core/theme.dart';
import '../../domain/cell_state.dart';

/// Renders a single cell in the minesweeper grid.
///
/// Handles visual states: hidden, revealed (with number), mine, flagged.
/// Tapping a revealed numbered cell triggers chord reveal (if adjacent
/// flag count matches the number).
class CellWidget extends StatelessWidget {
  const CellWidget({
    super.key,
    required this.x,
    required this.y,
    required this.cellState,
    required this.adjacentMines,
    required this.isMine,
    required this.cellSize,
    required this.onTap,
    required this.onLongPress,
  });

  final int x;
  final int y;
  final CellState? cellState;
  final int adjacentMines;
  final bool isMine;
  final double cellSize;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  bool get _isRevealed =>
      cellState?.status == CellStatus.revealed ||
      cellState?.status == CellStatus.mine;

  bool get _isFlagged => cellState?.status == CellStatus.flagged;
  bool get _isMineRevealed => cellState?.status == CellStatus.mine;

  /// Whether this is a revealed numbered cell that can be chord-tapped.
  bool get _isChordable =>
      cellState?.status == CellStatus.revealed &&
      cellState!.adjacentMines > 0;

  @override
  Widget build(BuildContext context) {
    // Allow tap on: hidden (non-flagged) cells OR revealed numbered cells (chord)
    final canTap = (!_isRevealed && !_isFlagged) || _isChordable;

    return GestureDetector(
      onTap: canTap ? onTap : null,
      onLongPress: (!_isRevealed) ? onLongPress : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        margin: EdgeInsets.all(cellSize * 0.02),
        decoration: BoxDecoration(
          color: _backgroundColor,
          borderRadius: BorderRadius.circular(cellSize * 0.1),
          border: Border.all(
            color: _borderColor,
            width: cellSize * 0.02,
          ),
        ),
        child: Center(child: _buildContent()),
      ),
    );
  }

  Color get _backgroundColor {
    if (_isMineRevealed) return AppTheme.cellMine;
    if (_isFlagged) return AppTheme.cellFlagged;
    if (_isRevealed) return AppTheme.cellRevealed;
    return AppTheme.cellHidden;
  }

  Color get _borderColor {
    if (_isMineRevealed) return AppTheme.cellMine.withValues(alpha: 0.7);
    if (_isFlagged) return AppTheme.cellFlagged.withValues(alpha: 0.7);
    if (_isRevealed) return AppTheme.cellRevealedBorder;
    return AppTheme.cellHiddenBorder;
  }

  Widget? _buildContent() {
    if (_isMineRevealed) {
      return Icon(
        Icons.close,
        color: Colors.white,
        size: cellSize * 0.45,
      );
    }

    if (_isFlagged) {
      return Icon(
        Icons.flag,
        color: Colors.amber,
        size: cellSize * 0.4,
      );
    }

    if (_isRevealed && cellState!.adjacentMines > 0) {
      return Text(
        '${cellState!.adjacentMines}',
        style: TextStyle(
          color: AppTheme.colorForNumber(cellState!.adjacentMines),
          fontSize: cellSize * 0.4,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      );
    }

    return null;
  }
}
