import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../application/score_provider.dart';

/// Heads-Up Display showing the current score and active multipliers.
class GameHud extends ConsumerWidget {
  const GameHud({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(scoreProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: AppTheme.hudBackground,
        border: Border(
          bottom: BorderSide(color: AppTheme.cellHiddenBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          // Score display
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SCORE',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  score.displayScore,
                  style: const TextStyle(
                    color: AppTheme.hudScore,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),

          // Multipliers
          _MultiplierChip(
            label: 'DIST',
            value: score.lastDistanceMultiplier,
            color: AppTheme.hudAccent,
          ),
          const SizedBox(width: 8),
          _MultiplierChip(
            label: 'SPEED',
            value: score.lastSpeedMultiplier,
            color: score.lastSpeedMultiplier > 1.0
                ? Colors.orangeAccent
                : AppTheme.hudAccent,
          ),
          const SizedBox(width: 8),
          _MultiplierChip(
            label: 'RISK',
            value: score.lastRiskMultiplier,
            color: score.lastRiskMultiplier > 1.0
                ? Colors.redAccent
                : AppTheme.hudAccent,
          ),
        ],
      ),
    );
  }
}

class _MultiplierChip extends StatelessWidget {
  const _MultiplierChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.6),
              fontSize: 8,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          Text(
            '${value.toStringAsFixed(1)}x',
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
