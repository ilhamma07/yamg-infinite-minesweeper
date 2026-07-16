import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../domain/score_state.dart';

/// Provides and manages the score state.
final scoreProvider = NotifierProvider<ScoreNotifier, ScoreState>(ScoreNotifier.new);

/// Data for a single revealed cell, used for per-tile score calculation.
class RevealedCellInfo {
  const RevealedCellInfo({required this.x, required this.y, required this.adjacentMines});

  final int x;
  final int y;
  final int adjacentMines;
}

class ScoreNotifier extends Notifier<ScoreState> {
  @override
  ScoreState build() => const ScoreState();

  /// Called when cells are revealed. Calculates score per tile individually.
  ///
  /// Each tile gets its own:
  ///   - **Distance multiplier**: based on that tile's distance from (0,0).
  ///     Tile near origin → low multiplier. Tile far away → high multiplier.
  ///   - **Risk multiplier**: based on that tile's adjacent mine count.
  ///     More adjacent mines → higher reward for the risk taken.
  ///   - **Speed multiplier**: shared across the batch, based on the time
  ///     interval since the previous reveal action. Faster reveals → higher.
  ///
  /// The HUD shows the average multipliers from this reveal action.
  void onCellsRevealed(List<RevealedCellInfo> cells, {bool doubleScore = false}) {
    if (cells.isEmpty) return;

    final now = DateTime.now().millisecondsSinceEpoch;

    // --- Speed multiplier (shared for the whole action) ---
    // Based on actual time interval since last reveal.
    final timeSinceLast = state.lastRevealTimeMs > 0
        ? now - state.lastRevealTimeMs
        : kSpeedComboWindowMs; // first reveal gets no speed bonus

    double speedMult;
    if (timeSinceLast <= 0) {
      speedMult = kMaxSpeedMultiplier;
    } else if (timeSinceLast < kSpeedComboWindowMs) {
      // Linear interpolation: 0ms → max, kSpeedComboWindowMs → 1.0
      final t = timeSinceLast / kSpeedComboWindowMs;
      speedMult = kMaxSpeedMultiplier - t * (kMaxSpeedMultiplier - 1.0);
    } else {
      speedMult = 1.0;
    }

    // --- Per-tile scoring ---
    double totalPoints = 0;
    double sumDistMult = 0;
    double sumRiskMult = 0;
    final powerUpMult = doubleScore ? 2.0 : 1.0;

    for (final cell in cells) {
      // Distance multiplier: based on THIS tile's distance from origin
      final distance = sqrt((cell.x * cell.x + cell.y * cell.y).toDouble());
      final distMult = 1.0 + (distance / kDistanceDivisor);

      // Risk multiplier: based on THIS tile's adjacent mine count
      final riskMult = 1.0 + (cell.adjacentMines * kRiskPerAdjacentMine);

      // Score for this individual tile
      totalPoints += kBasePoints * distMult * speedMult * riskMult * powerUpMult;

      sumDistMult += distMult;
      sumRiskMult += riskMult;
    }

    // Average multipliers for HUD display
    final avgDistMult = sumDistMult / cells.length;
    final avgRiskMult = sumRiskMult / cells.length;

    state = state.copyWith(
      totalScore: state.totalScore + totalPoints,
      lastDistanceMultiplier: avgDistMult,
      lastSpeedMultiplier: speedMult,
      lastRiskMultiplier: avgRiskMult,
      lastRevealTimeMs: now,
    );
  }

  /// Award bonus points for correctly placed flags at game over.
  ///
  /// Each flag on an actual mine earns [kFlagBonusPoints]. The bonus
  /// is added to the total score. The count is stored for display and
  /// [ScoreState.flagBonus] is derived from it automatically.
  void awardFlagBonus(int correctFlagCount) {
    if (correctFlagCount <= 0) return;
    final bonus = correctFlagCount * kFlagBonusPoints;
    state = state.copyWith(totalScore: state.totalScore + bonus, correctFlags: correctFlagCount);
  }

  /// Undo a previously awarded flag bonus (used when reviving after a
  /// game over so the bonus isn't double-counted when the run ends).
  void reverseFlagBonus() {
    if (state.correctFlags <= 0) return;
    final bonus = state.correctFlags * kFlagBonusPoints;
    state = state.copyWith(totalScore: state.totalScore - bonus, correctFlags: 0);
  }

  /// Reset score state for a new game.
  void reset() {
    state = const ScoreState();
  }

  /// Restore score state from a saved game.
  void loadState(ScoreState savedState) {
    state = savedState;
  }
}
