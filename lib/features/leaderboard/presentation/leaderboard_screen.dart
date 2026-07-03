import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../settings/application/theme_provider.dart';

/// Placeholder leaderboard screen.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch theme so the screen rebuilds on theme change
    ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.leaderboard_outlined,
              size: 64,
              color: AppTheme.hudText.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'LEADERBOARD',
              style: TextStyle(
                color: AppTheme.hudAccent,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                letterSpacing: 4,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Coming soon',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.4),
                fontSize: 14,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
