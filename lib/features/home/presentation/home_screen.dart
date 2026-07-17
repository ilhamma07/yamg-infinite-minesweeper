import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../daily/application/daily_history_provider.dart';
import '../../daily/presentation/daily_screen.dart';
import '../../game/application/camera_provider.dart';
import '../../game/application/game_provider.dart';
import '../../game/application/high_score_provider.dart';
import '../../game/application/save_game_provider.dart';
import '../../game/application/score_provider.dart';
import '../../game/presentation/game_screen.dart';
import '../../settings/application/theme_provider.dart';

/// Main home screen showing the high score and a play button.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highScore = ref.watch(highScoreProvider);
    final hasSavedGame = ref.watch(saveGameProvider);
    final hasDailySave = ref.watch(dailySaveProvider);
    final dailyCompleted = ref.watch(dailyCompletedProvider);
    final dailyStreak = ref.watch(dailyHistoryProvider).streak;
    ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Text(
              'YAMG',
              style: TextStyle(
                color: AppTheme.hudText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
                letterSpacing: 2,
              ),
            ),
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
                color: highScore > 0 ? AppTheme.hudScore : AppTheme.hudText.withValues(alpha: 0.3),
                fontSize: 48,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 4,
              ),
            ),

            const SizedBox(height: 56),

            // Continue button (only when a saved game exists)
            if (hasSavedGame) ...[
              SizedBox(
                width: 200,
                height: 56,
                child: ElevatedButton(
                  onPressed: () => _continueGame(context, ref),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.hudAccent,
                    foregroundColor: AppTheme.background,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'CONTINUE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: 200,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => _startNewGame(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.hudText,
                    side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.3), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'NEW GAME',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
            ],

            // Play button (only when no saved game)
            if (!hasSavedGame)
              SizedBox(
                width: 200,
                height: 56,
                child: ElevatedButton(
                  onPressed: () => _startNewGame(context, ref),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.hudAccent,
                    foregroundColor: AppTheme.background,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'PLAY',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 6,
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // Daily challenge button
            if (dailyCompleted)
              SizedBox(
                width: 220,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => _openDailyScreen(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.hudText.withValues(alpha: 0.3),
                    side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.15), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'DAILY CHALLENGE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 3,
                    ),
                  ),
                ),
              )
            else if (hasDailySave)
              SizedBox(
                width: 220,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => _openDailyScreen(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.hudScore,
                    foregroundColor: AppTheme.background,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text(
                    'CONTINUE DAILY',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 3,
                    ),
                  ),
                ),
              )
            else
              SizedBox(
                width: 220,
                height: 48,
                child: OutlinedButton(
                  onPressed: () => _openDailyScreen(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.hudScore,
                    side: BorderSide(color: AppTheme.hudScore.withValues(alpha: 0.5), width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text(
                    'DAILY CHALLENGE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 3,
                    ),
                  ),
                ),
              ),
            if (dailyStreak > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '🔥 $dailyStreak-day streak',
                  style: TextStyle(
                    color: AppTheme.hudAccent.withValues(alpha: 0.7),
                    fontSize: 11,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _startNewGame(BuildContext context, WidgetRef ref) {
    ref.read(gameProvider.notifier).restart();
    ref.read(cameraProvider.notifier).reset();

    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
  }

  void _openDailyScreen(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DailyScreen()));
  }

  Future<void> _continueGame(BuildContext context, WidgetRef ref) async {
    final saved = await ref.read(saveGameProvider.notifier).load();
    if (!context.mounted) return;

    if (saved == null) {
      // Save was corrupted — fall back to new game
      _startNewGame(context, ref);
      return;
    }

    ref.read(gameProvider.notifier).loadState(saved.game);
    ref.read(scoreProvider.notifier).loadState(saved.score);
    ref.read(cameraProvider.notifier).loadState(saved.camera);

    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GameScreen()));
  }
}
