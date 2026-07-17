import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../game/application/camera_provider.dart';
import '../../game/application/game_provider.dart';
import '../../game/application/save_game_provider.dart';
import '../../game/application/score_provider.dart';
import '../../game/presentation/game_screen.dart';
import '../../settings/application/theme_provider.dart';
import '../application/daily_history_provider.dart';
import 'widgets/calendar_grid.dart';

class DailyScreen extends ConsumerWidget {
  const DailyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(dailyHistoryProvider);
    final hasSave = ref.watch(dailySaveProvider);
    final completed = ref.watch(dailyCompletedProvider);
    ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            // Header
            Padding(
              padding: const EdgeInsets.only(top: 0, bottom: 8, left: 20, right: 20),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.hudText.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.hudText.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back,
                        size: 20,
                        color: AppTheme.hudText.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'DAILY CHALLENGE',
                    style: TextStyle(
                      color: AppTheme.hudScore,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                      letterSpacing: 4,
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Streak
            if (history.streak > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  '🔥 ${history.streak}-DAY STREAK',
                  style: TextStyle(
                    color: AppTheme.hudAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'PLAY TODAY TO START A STREAK',
                  style: TextStyle(
                    color: AppTheme.hudText.withValues(alpha: 0.4),
                    fontSize: 11,
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
              ),

            // Calendar
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: CalendarGrid(),
            ),

            const SizedBox(height: 8),

            // Legend
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: Row(
                children: [
                  _LegendSwatch(color: AppTheme.hudScore.withValues(alpha: 0.25)),
                  const SizedBox(width: 6),
                  Text('completed', style: _legendTextStyle),
                  const Spacer(),
                  _LegendSwatch(color: AppTheme.hudScore.withValues(alpha: 0.1)),
                  const SizedBox(width: 6),
                  Text('played', style: _legendTextStyle),
                ],
              ),
            ),

            const Spacer(),

            // Action button
            Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: _ActionButton(
                completed: completed,
                hasSave: hasSave,
                onPlay: () => _startDaily(context, ref),
                onContinue: () => _continueDaily(context, ref),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startDaily(BuildContext context, WidgetRef ref) {
    ref.read(gameProvider.notifier).startDaily();
    ref.read(cameraProvider.notifier).reset();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const GameScreen(),
    ));
  }

  Future<void> _continueDaily(BuildContext context, WidgetRef ref) async {
    final saved = await ref.read(dailySaveProvider.notifier).load();
    if (!context.mounted) return;
    if (saved == null) {
      _startDaily(context, ref);
      return;
    }
    ref.read(gameProvider.notifier).loadState(saved.game);
    ref.read(scoreProvider.notifier).loadState(saved.score);
    ref.read(cameraProvider.notifier).loadState(saved.camera);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const GameScreen(),
    ));
  }
}

class _ActionButton extends StatelessWidget {
  final bool completed;
  final bool hasSave;
  final VoidCallback onPlay;
  final VoidCallback onContinue;

  const _ActionButton({
    required this.completed,
    required this.hasSave,
    required this.onPlay,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    if (completed) {
      return SizedBox(
        width: 220,
        height: 48,
        child: OutlinedButton(
          onPressed: null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.hudText.withValues(alpha: 0.3),
            side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.15), width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text(
            'COMPLETED',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              letterSpacing: 3,
            ),
          ),
        ),
      );
    }

    if (hasSave) {
      return SizedBox(
        width: 220,
        height: 48,
        child: ElevatedButton(
          onPressed: onContinue,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.hudScore,
            foregroundColor: AppTheme.background,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 0,
          ),
          child: const Text(
            'CONTINUE',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              letterSpacing: 3,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 220,
      height: 48,
      child: ElevatedButton(
        onPressed: onPlay,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.hudScore,
          foregroundColor: AppTheme.background,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
        child: const Text(
          'PLAY',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            letterSpacing: 4,
          ),
        ),
      ),
    );
  }
}

class _LegendSwatch extends StatelessWidget {
  final Color color;
  const _LegendSwatch({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

final _legendTextStyle = TextStyle(
  color: AppTheme.hudText.withValues(alpha: 0.4),
  fontSize: 11,
  fontFamily: 'monospace',
);
