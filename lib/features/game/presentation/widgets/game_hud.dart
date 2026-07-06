import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../application/score_provider.dart';

/// Heads-Up Display showing the current score and a pause button.
class GameHud extends ConsumerWidget {
  const GameHud({super.key, this.onPause});

  final VoidCallback? onPause;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(scoreProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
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
                  style: TextStyle(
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

          // Pause button (right side)
          if (onPause != null)
            GestureDetector(
              onTap: onPause,
              child: Icon(
                Icons.pause,
                color: AppTheme.hudText.withValues(alpha: 0.7),
                size: 24,
              ),
            ),
        ],
      ),
    );
  }
}
