import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../game/application/camera_provider.dart';
import '../../game/application/game_provider.dart';
import '../../game/application/high_score_provider.dart';
import '../../game/presentation/game_screen.dart';
import '../../settings/application/theme_provider.dart';

/// Main home screen showing the high score and a play button.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highScore = ref.watch(highScoreProvider);
    // Watch theme so the screen rebuilds on theme change
    ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Text(
              'INFINITE',
              style: TextStyle(
                color: AppTheme.hudText,
                fontSize: 16,
                fontWeight: FontWeight.w300,
                fontFamily: 'monospace',
                letterSpacing: 8,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'MINESWEEPER',
              style: TextStyle(
                color: AppTheme.hudAccent,
                fontSize: 32,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 6,
              ),
            ),

            const SizedBox(height: 48),

            // High score section
            Text(
              'HIGH SCORE',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontSize: 12,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              highScore > 0 ? '$highScore' : '---',
              style: TextStyle(
                color: highScore > 0
                    ? AppTheme.hudScore
                    : AppTheme.hudText.withValues(alpha: 0.3),
                fontSize: 48,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 4,
              ),
            ),

            const SizedBox(height: 56),

            // Play button
            SizedBox(
              width: 200,
              height: 56,
              child: ElevatedButton(
                onPressed: () => _startGame(context, ref),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.hudAccent,
                  foregroundColor: AppTheme.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'PLAY',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 6,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startGame(BuildContext context, WidgetRef ref) {
    // restart() internally resets score and game state
    ref.read(gameProvider.notifier).restart();
    ref.read(cameraProvider.notifier).reset();

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const GameScreen(),
      ),
    );
  }
}
