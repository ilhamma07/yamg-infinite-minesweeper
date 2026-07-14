import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../settings/application/theme_provider.dart';
import '../application/stats_provider.dart';
import '../domain/profile_stats.dart';

/// Profile summary screen showing lifetime gameplay stats.
///
/// Add new metrics by extending [ProfileStats] and appending a [_StatTile]
/// (or a row in [_StatGrid]) below — the layout scrolls to fit.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(themeProvider);
    final stats = ref.watch(statsProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 8),
              // Header with back button.
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.arrow_back, color: AppTheme.hudText.withValues(alpha: 0.7)),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        'PROFILE',
                        style: TextStyle(
                          color: AppTheme.hudAccent,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          letterSpacing: 4,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 48), // balances the back button
                ],
              ),
              const SizedBox(height: 24),
              Expanded(child: _StatsBody(stats: stats)),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.stats});

  final ProfileStats stats;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(text: 'RECORDS'),
          const SizedBox(height: 12),
          _StatTile(
            icon: Icons.emoji_events_outlined,
            label: 'HIGH SCORE',
            value: _fmt(stats.highScore),
          ),
          const SizedBox(height: 10),
          _StatTile(
            icon: Icons.today_outlined,
            label: 'HIGHEST DAILY SCORE',
            value: _fmt(stats.highestDailyScore),
          ),
          const SizedBox(height: 10),
          _StatTile(
            icon: Icons.explore_outlined,
            label: 'MOST CELLS IN A GAME',
            value: _fmt(stats.highestCellRevealed),
          ),
          const SizedBox(height: 10),
          _StatTile(
            icon: Icons.flag_outlined,
            label: 'BEST FLAGS RIGHT',
            value: _fmt(stats.highestFlagsRight),
          ),
          const SizedBox(height: 28),

          _SectionLabel(text: 'TOTALS'),
          const SizedBox(height: 12),
          _StatTile(
            icon: Icons.grid_on_outlined,
            label: 'TOTAL CELLS REVEALED',
            value: _fmt(stats.totalCellsRevealed),
          ),
          const SizedBox(height: 10),
          _StatTile(
            icon: Icons.outlined_flag,
            label: 'TOTAL FLAGS RIGHT',
            value: _fmt(stats.totalFlagsRight),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'More stats coming soon',
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.25),
                fontSize: 11,
                fontFamily: 'monospace',
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  /// Thousands-separated integer formatting (e.g. 12345 -> 12,345).
  static String _fmt(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

/// Section label matching the account/settings screen style.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppTheme.hudText.withValues(alpha: 0.5),
        fontSize: 12,
        fontWeight: FontWeight.bold,
        fontFamily: 'monospace',
        letterSpacing: 3,
      ),
    );
  }
}

/// A stat row: icon + label on the left, value on the right.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.hudAccent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.hudText.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.hudAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppTheme.hudText.withValues(alpha: 0.7),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
                letterSpacing: 1,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppTheme.hudScore,
              fontSize: 16,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}
