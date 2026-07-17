import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../../application/camera_provider.dart';
import '../../application/game_provider.dart';
import '../../application/save_game_provider.dart';
import '../../application/score_provider.dart';

/// Full-screen pause menu overlay with Resume, Home, and Restart.
class PauseMenuOverlay extends ConsumerWidget {
  const PauseMenuOverlay({super.key, required this.onResume});

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gameProvider);
    return Container(
      color: AppTheme.overlayBackground,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'PAUSED',
              style: TextStyle(
                color: AppTheme.hudAccent,
                fontSize: 36,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 48),

            // Resume
            SizedBox(
              width: 200,
              child: OutlinedButton.icon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow, size: 20),
                label: const Text(
                  'RESUME',
                  style: TextStyle(letterSpacing: 3, fontFamily: 'monospace'),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.hudAccent,
                  side: BorderSide(color: AppTheme.hudAccent, width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Home (save & quit)
            SizedBox(
              width: 200,
              child: OutlinedButton.icon(
                onPressed: () => _saveAndGoHome(context, ref),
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
            ),
            const SizedBox(height: 12),

            // Settings — change theme / sound / haptics mid-game
            SizedBox(
              width: 200,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                icon: const Icon(Icons.settings_outlined, size: 20),
                label: const Text(
                  'SETTINGS',
                  style: TextStyle(letterSpacing: 3, fontFamily: 'monospace'),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.hudText,
                  side: BorderSide(color: AppTheme.hudText.withValues(alpha: 0.3), width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Restart — not available in daily mode (one attempt only)
            if (!game.isDaily) ...[
              SizedBox(
                width: 200,
                child: OutlinedButton.icon(
                  onPressed: () {
                    ref.read(gameProvider.notifier).restart();
                    ref.read(cameraProvider.notifier).reset();
                    onResume();
                  },
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text(
                    'RESTART',
                    style: TextStyle(letterSpacing: 3, fontFamily: 'monospace'),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.gameOverText,
                    side: BorderSide(color: AppTheme.gameOverText.withValues(alpha: 0.5), width: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _saveAndGoHome(BuildContext context, WidgetRef ref) async {
    final game = ref.read(gameProvider);
    final score = ref.read(scoreProvider);
    final camera = ref.read(cameraProvider);

    // Only save if the game is in progress and has started
    if (game.isPlaying && game.hasStarted) {
      if (game.isDaily) {
        await ref.read(dailySaveProvider.notifier).save(game: game, score: score, camera: camera);
      } else {
        await ref.read(saveGameProvider.notifier).save(game: game, score: score, camera: camera);
      }
    }

    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }
}
