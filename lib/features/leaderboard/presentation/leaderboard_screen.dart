import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../account/application/account_provider.dart';
import '../../settings/application/theme_provider.dart';
import '../application/leaderboard_provider.dart';
import '../domain/leaderboard_entry.dart';

/// Leaderboard screen showing the top global scores from Firestore.
/// Toggles between ALL TIME and DAILY CHALLENGE.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  bool _showDaily = false;

  @override
  Widget build(BuildContext context) {
    ref.watch(themeProvider);
    final lb = _showDaily
        ? ref.watch(dailyLeaderboardProvider)
        : ref.watch(leaderboardProvider);
    final account = ref.watch(accountProvider).value;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 24),
            // Header
            Center(
              child: Text(
                'LEADERBOARD',
                style: TextStyle(
                  color: AppTheme.hudAccent,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 4,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Toggle: ALL TIME / DAILY CHALLENGE
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _showDaily = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: !_showDaily
                                  ? AppTheme.hudAccent
                                  : AppTheme.hudText.withValues(alpha: 0.1),
                              width: 2,
                            ),
                          ),
                        ),
                        child: Text(
                          'ALL TIME',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: !_showDaily
                                ? AppTheme.hudAccent
                                : AppTheme.hudText.withValues(alpha: 0.4),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _showDaily = true);
                        ref.read(dailyLeaderboardProvider.notifier).refresh();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _showDaily
                                  ? AppTheme.hudScore
                                  : AppTheme.hudText.withValues(alpha: 0.1),
                              width: 2,
                            ),
                          ),
                        ),
                        child: Text(
                          'DAILY CHALLENGE',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _showDaily
                                ? AppTheme.hudScore
                                : AppTheme.hudText.withValues(alpha: 0.4),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Current user rank banner
            if (lb.userRank != null && account != null)
              _UserRankBanner(rank: lb.userRank!, name: account.name),

            const SizedBox(height: 8),

            // Content
            Expanded(
              child: lb.isLoading
                  ? Center(child: CircularProgressIndicator(color: AppTheme.hudAccent))
                  : lb.error != null
                  ? _ErrorView(
                      error: lb.error!,
                      onRetry: () => _showDaily
                          ? ref.read(dailyLeaderboardProvider.notifier).refresh()
                          : ref.read(leaderboardProvider.notifier).refresh(),
                    )
                  : lb.entries.isEmpty
                  ? _EmptyView()
                  : RefreshIndicator(
                      color: AppTheme.hudAccent,
                      backgroundColor: AppTheme.background,
                      onRefresh: () => _showDaily
                          ? ref.read(dailyLeaderboardProvider.notifier).refresh()
                          : ref.read(leaderboardProvider.notifier).refresh(),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: lb.entries.length,
                        itemBuilder: (context, index) {
                          final entry = lb.entries[index];
                          final isCurrentUser = account != null && entry.uid == account.uid;
                          return _LeaderboardTile(
                            rank: index + 1,
                            entry: entry,
                            isCurrentUser: isCurrentUser,
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Banner showing the current user's global rank.
class _UserRankBanner extends StatelessWidget {
  const _UserRankBanner({required this.rank, required this.name});

  final int rank;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.hudAccent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.hudAccent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events_outlined, size: 20, color: AppTheme.hudAccent),
          const SizedBox(width: 12),
          Text(
            'YOUR RANK',
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.5),
              fontSize: 11,
              fontFamily: 'monospace',
              letterSpacing: 2,
            ),
          ),
          const Spacer(),
          Text(
            '#$rank',
            style: TextStyle(
              color: AppTheme.hudAccent,
              fontSize: 20,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}

/// A single row in the leaderboard list.
class _LeaderboardTile extends StatelessWidget {
  const _LeaderboardTile({required this.rank, required this.entry, required this.isCurrentUser});

  final int rank;
  final LeaderboardEntry entry;
  final bool isCurrentUser;

  @override
  Widget build(BuildContext context) {
    final rankColor = switch (rank) {
      1 => const Color(0xFFFFD700), // Gold
      2 => const Color(0xFFC0C0C0), // Silver
      3 => const Color(0xFFCD7F32), // Bronze
      _ => AppTheme.hudText.withValues(alpha: 0.4),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isCurrentUser
            ? AppTheme.hudAccent.withValues(alpha: 0.08)
            : AppTheme.hudText.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCurrentUser
              ? AppTheme.hudAccent.withValues(alpha: 0.3)
              : AppTheme.hudText.withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        children: [
          // Rank
          SizedBox(
            width: 36,
            child: rank <= 3
                ? Icon(Icons.emoji_events, size: 20, color: rankColor)
                : Text(
                    '#$rank',
                    style: TextStyle(
                      color: rankColor,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
          ),
          const SizedBox(width: 10),

          // Avatar
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.hudAccent.withValues(alpha: 0.12),
              border: Border.all(
                color: isCurrentUser
                    ? AppTheme.hudAccent.withValues(alpha: 0.4)
                    : AppTheme.hudText.withValues(alpha: 0.1),
              ),
            ),
            child: entry.photoUrl != null
                ? ClipOval(
                    child: Image.network(
                      entry.photoUrl!,
                      width: 32,
                      height: 32,
                      fit: BoxFit.cover,
                      errorBuilder: (_, e, st) => Icon(
                        Icons.person,
                        size: 16,
                        color: AppTheme.hudText.withValues(alpha: 0.3),
                      ),
                    ),
                  )
                : Icon(Icons.person, size: 16, color: AppTheme.hudText.withValues(alpha: 0.3)),
          ),
          const SizedBox(width: 12),

          // Name + cells revealed
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name.toUpperCase(),
                  style: TextStyle(
                    color: isCurrentUser ? AppTheme.hudAccent : AppTheme.hudText,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    letterSpacing: 1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.cellsRevealed} cells',
                  style: TextStyle(
                    color: AppTheme.hudText.withValues(alpha: 0.35),
                    fontSize: 10,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),

          // Score
          Text(
            '${entry.score}',
            style: TextStyle(
              color: isCurrentUser ? AppTheme.hudAccent : AppTheme.hudScore,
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

/// Shown when the leaderboard is empty.
class _EmptyView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.leaderboard_outlined,
            size: 48,
            color: AppTheme.hudText.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            'No scores yet',
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.4),
              fontSize: 14,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Play a game to get on the board!',
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.3),
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

/// Error view with a retry button.
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.wifi_off_outlined, size: 48, color: AppTheme.hudText.withValues(alpha: 0.2)),
          const SizedBox(height: 16),
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.hudText.withValues(alpha: 0.4),
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: onRetry,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.hudAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.hudAccent.withValues(alpha: 0.3)),
              ),
              child: Text(
                'RETRY',
                style: TextStyle(
                  color: AppTheme.hudAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
