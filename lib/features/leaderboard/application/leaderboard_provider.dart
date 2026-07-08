import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../account/application/account_provider.dart';
import '../domain/leaderboard_entry.dart';
import 'leaderboard_service.dart';

/// Provides the singleton [LeaderboardService] instance.
final leaderboardServiceProvider = Provider<LeaderboardService>((ref) {
  return LeaderboardService();
});

/// State for the leaderboard screen.
class LeaderboardState {
  const LeaderboardState({
    this.entries = const [],
    this.userRank,
    this.isLoading = false,
    this.error,
  });

  final List<LeaderboardEntry> entries;
  final int? userRank;
  final bool isLoading;
  final String? error;

  LeaderboardState copyWith({
    List<LeaderboardEntry>? entries,
    int? userRank,
    bool? isLoading,
    String? error,
  }) => LeaderboardState(
    entries: entries ?? this.entries,
    userRank: userRank ?? this.userRank,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

/// Manages leaderboard data: fetching top scores and the current user's rank.
final leaderboardProvider = NotifierProvider<LeaderboardNotifier, LeaderboardState>(
  LeaderboardNotifier.new,
);

class LeaderboardNotifier extends Notifier<LeaderboardState> {
  @override
  LeaderboardState build() {
    // Defer the initial fetch to avoid reading state before build() returns.
    Future.microtask(() => refresh());
    return const LeaderboardState(isLoading: true);
  }

  /// Fetches the top 50 scores and the current user's rank.
  Future<void> refresh() async {
    state = const LeaderboardState(isLoading: true);
    try {
      final service = ref.read(leaderboardServiceProvider);
      final entries = await service.getTopScores();

      // Get current user's rank if signed in.
      int? rank;
      try {
        final account = ref.read(accountProvider).value;
        if (account != null) {
          rank = await service.getUserRank(account.uid);
        }
      } catch (_) {
        // Account provider may not be ready yet — skip rank lookup.
      }

      state = LeaderboardState(entries: entries, userRank: rank);
    } catch (e) {
      debugPrint('Leaderboard fetch error: $e');
      state = const LeaderboardState(error: 'Failed to load leaderboard');
    }
  }

  /// Submits a score to the leaderboard and refreshes the data.
  Future<void> submitScore({
    required String uid,
    required String name,
    required int score,
    required int cellsRevealed,
    String? photoUrl,
  }) async {
    try {
      final service = ref.read(leaderboardServiceProvider);
      await service.submitScore(
        uid: uid,
        name: name,
        score: score,
        cellsRevealed: cellsRevealed,
        photoUrl: photoUrl,
      );
      // Refresh so the new score appears in the list.
      await refresh();
    } catch (e) {
      debugPrint('Leaderboard submit error: $e');
    }
  }
}

/// Manages the daily challenge leaderboard.
final dailyLeaderboardProvider =
    NotifierProvider<DailyLeaderboardNotifier, LeaderboardState>(
  DailyLeaderboardNotifier.new,
);

class DailyLeaderboardNotifier extends Notifier<LeaderboardState> {
  @override
  LeaderboardState build() {
    Future.microtask(() => refresh());
    return const LeaderboardState(isLoading: true);
  }

  Future<void> refresh() async {
    state = const LeaderboardState(isLoading: true);
    try {
      final service = ref.read(leaderboardServiceProvider);
      final entries = await service.getDailyTopScores();

      int? rank;
      try {
        final account = ref.read(accountProvider).value;
        if (account != null) {
          rank = await service.getDailyUserRank(account.uid);
        }
      } catch (_) {}

      state = LeaderboardState(entries: entries, userRank: rank);
    } catch (e) {
      debugPrint('Daily leaderboard fetch error: $e');
      state = const LeaderboardState(error: 'Failed to load daily leaderboard');
    }
  }

  Future<void> submitScore({
    required String uid,
    required String name,
    required int score,
    required int cellsRevealed,
    String? photoUrl,
  }) async {
    try {
      final service = ref.read(leaderboardServiceProvider);
      await service.submitDailyScore(
        uid: uid,
        name: name,
        score: score,
        cellsRevealed: cellsRevealed,
        photoUrl: photoUrl,
      );
      await refresh();
    } catch (e) {
      debugPrint('Daily leaderboard submit error: $e');
    }
  }
}
