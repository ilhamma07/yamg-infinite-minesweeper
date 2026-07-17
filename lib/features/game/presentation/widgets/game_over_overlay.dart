import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../../account/application/account_provider.dart';
import '../../../ads/application/ad_gate_provider.dart';
import '../../../ads/application/ad_provider.dart';
import '../../../daily/application/daily_history_provider.dart';
import '../../../leaderboard/application/leaderboard_provider.dart';
import '../../../profile/application/stats_provider.dart';
import '../../application/camera_provider.dart';
import '../../application/game_provider.dart';
import '../../application/high_score_provider.dart';
import '../../application/save_game_provider.dart';
import '../../application/score_provider.dart';

/// Full-screen overlay shown when the player taps a mine.
class GameOverOverlay extends ConsumerStatefulWidget {
  const GameOverOverlay({super.key});

  @override
  ConsumerState<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends ConsumerState<GameOverOverlay> {
  bool _scoreSaved = false;
  bool _isNewBest = false;

  @override
  void initState() {
    super.initState();
    // Defer score submission when a revive is still on the table — reviving
    // continues the same run, so submitting now would double-count stats.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_canOfferReviveNow()) _finalize();
    });
  }

  /// Whether a "watch ad to revive" offer can be shown right now.
  bool _canOfferReviveNow() {
    final game = ref.read(gameProvider);
    if (game.isDaily || !game.canRevive) return false;
    if (!ref.read(rewardedAdProvider)) return false;
    return ref.read(adGateProvider.notifier).canUse(AdReward.revive);
  }

  /// Submit score, stats, and leaderboard exactly once. Called when the run
  /// truly ends (no revive taken).
  void _finalize() {
    if (_scoreSaved) return;
    _scoreSaved = true;
    final game = ref.read(gameProvider);
    final score = ref.read(scoreProvider).totalScore.toInt();
    final correctFlags = ref.read(scoreProvider).correctFlags;
    final cellsRevealed = game.totalRevealed;
    final isDaily = game.isDaily;

    // Fold this run into lifetime profile stats.
    ref
        .read(statsProvider.notifier)
        .recordGame(
          score: score,
          cellsRevealed: cellsRevealed,
          flagsRight: correctFlags,
          isDaily: isDaily,
        );
    // Only update local high score for classic mode.
    if (!isDaily) {
      ref.read(highScoreProvider.notifier).submit(score).then((newBest) {
        if (mounted) setState(() => _isNewBest = newBest);
      });
    } else {
      // Mark today's daily as completed and clear the save.
      ref.read(dailyCompletedProvider.notifier).markCompleted();
      ref.read(dailySaveProvider.notifier).clear();
      ref.read(dailyHistoryProvider.notifier).recordComplete(score);
    }

    // Submit to Firestore leaderboard.
    final account = ref.read(accountProvider).value;
    if (account != null) {
      // Sync lifetime summary stats to the cloud so they survive reinstall.
      // Fire-and-forget; a failed write must not surface as an uncaught error.
      ref
          .read(leaderboardServiceProvider)
          .syncStats(account.uid, ref.read(statsProvider))
          .catchError((Object e) => debugPrint('stats sync skipped: $e'));
      if (isDaily) {
        ref
            .read(dailyLeaderboardProvider.notifier)
            .submitScore(
              uid: account.uid,
              name: account.name,
              score: score,
              cellsRevealed: cellsRevealed,
              photoUrl: account.photoUrl,
            );
      } else {
        ref
            .read(leaderboardProvider.notifier)
            .submitScore(
              uid: account.uid,
              name: account.name,
              score: score,
              cellsRevealed: cellsRevealed,
              photoUrl: account.photoUrl,
            );
      }
    }
  }

  /// Watch a rewarded ad and, on reward, revive the current run.
  Future<void> _watchAdToRevive() async {
    final rewarded = await ref.read(rewardedAdProvider.notifier).showReward(() {
      ref.read(gameProvider.notifier).reviveGame();
      ref.read(adGateProvider.notifier).record(AdReward.revive);
    });
    if (!rewarded && mounted) {
      // Ad wasn't available/completed — nothing changes, overlay stays.
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final score = ref.watch(scoreProvider);
    final game = ref.watch(gameProvider);
    final baseScore = (score.totalScore - score.flagBonus).toInt();

    return Container(
      color: AppTheme.overlayBackground,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'GAME OVER',
              style: TextStyle(
                color: AppTheme.gameOverText,
                fontSize: 36,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 6,
              ),
            ),
            if (game.isDaily) ...[
              const SizedBox(height: 8),
              Text(
                'DAILY CHALLENGE',
                style: TextStyle(
                  color: AppTheme.hudScore.withValues(alpha: 0.7),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 3,
                ),
              ),
            ],
            const SizedBox(height: 24),

            // --- Score breakdown ---
            Text(
              'SCORE',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontSize: 12,
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 4),
            // Cells revealed score
            Text(
              'Revealed ${ref.read(gameProvider).totalRevealed} cells: $baseScore',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.6),
                fontSize: 14,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 4),
            // Flags correct score
            Text(
              'Flags correct ${score.correctFlags}: +${score.flagBonus.toInt()}',
              style: TextStyle(
                color: score.correctFlags > 0
                    ? AppTheme.hudScore.withValues(alpha: 0.8)
                    : AppTheme.hudText.withValues(alpha: 0.6),
                fontSize: 14,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 12),

            // --- Total ---
            Text(
              'TOTAL',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.5),
                fontSize: 12,
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              score.displayScore,
              style: TextStyle(
                color: AppTheme.hudScore,
                fontSize: 48,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 4,
              ),
            ),
            if (_isNewBest) ...[
              const SizedBox(height: 8),
              Text(
                'NEW BEST!',
                style: TextStyle(
                  color: AppTheme.hudAccent,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 3,
                ),
              ),
            ],
            const SizedBox(height: 40),
            // Rewarded revive: continue this run instead of ending it.
            if (_canOfferReviveNow()) ...[
              FilledButton.icon(
                onPressed: _watchAdToRevive,
                icon: const Icon(Icons.play_circle_outline, size: 20),
                label: const Text(
                  'WATCH AD TO REVIVE',
                  style: TextStyle(letterSpacing: 2, fontFamily: 'monospace'),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.hudAccent,
                  foregroundColor: AppTheme.background,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 20),
            ],
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    _finalize();
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  },
                  icon: const Icon(Icons.home_outlined, size: 20),
                  label: const Text(
                    'HOME',
                    style: TextStyle(letterSpacing: 3, fontFamily: 'monospace'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.hudText,
                    side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.3), width: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                // No restart for daily — one attempt only
                if (!game.isDaily) ...[
                  const SizedBox(width: 16),
                  OutlinedButton.icon(
                    onPressed: () {
                      _finalize();
                      ref.read(gameProvider.notifier).restart();
                      ref.read(cameraProvider.notifier).reset();
                    },
                    icon: const Icon(Icons.refresh, size: 20),
                    label: const Text(
                      'RESTART',
                      style: TextStyle(letterSpacing: 3, fontFamily: 'monospace'),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.hudAccent,
                      side: BorderSide(color: AppTheme.hudAccent, width: 1.5),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
