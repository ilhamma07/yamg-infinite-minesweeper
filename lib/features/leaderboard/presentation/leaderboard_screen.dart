import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// Placeholder leaderboard screen.
class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
            const Text(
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
