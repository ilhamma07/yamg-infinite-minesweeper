import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../application/camera_provider.dart';
import '../../application/game_provider.dart';
import '../../application/score_provider.dart';

/// Full-screen overlay shown when the player taps a mine.
class GameOverOverlay extends ConsumerWidget {
  const GameOverOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = ref.watch(scoreProvider);

    return Container(
      color: AppTheme.overlayBackground,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'GAME OVER',
              style: TextStyle(
                color: AppTheme.gameOverText,
                fontSize: 36,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'FINAL SCORE',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontSize: 12,
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              score.displayScore,
              style: const TextStyle(
                color: AppTheme.hudScore,
                fontSize: 48,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 4,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Cells revealed: ${ref.read(gameProvider).totalRevealed}',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontSize: 14,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 40),
            OutlinedButton.icon(
              onPressed: () {
                ref.read(gameProvider.notifier).restart();
                ref.read(cameraProvider.notifier).reset();
              },
              icon: const Icon(Icons.refresh, size: 20),
              label: const Text(
                'RESTART',
                style: TextStyle(
                  letterSpacing: 3,
                  fontFamily: 'monospace',
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.hudAccent,
                side: const BorderSide(color: AppTheme.hudAccent, width: 1.5),
                padding: const EdgeInsets.symmetric(
                    horizontal: 32, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
