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

/// Manages the daily challenge leaderboard.
final dailyLeaderboardProvider =
    NotifierProvider<DailyLeaderboardNotifier, LeaderboardState>(
  DailyLeaderboardNotifier.new,
);

/// Shared logic for both all-time and daily leaderboard notifiers.
abstract class _LeaderboardNotifierBase extends Notifier<LeaderboardState> {
  bool get _isDaily;
  String get _errorLabel;

  @override
  LeaderboardState build() {
    Future.microtask(() => refresh());
    return const LeaderboardState(isLoading: true);
  }

  Future<void> refresh() async {
    state = const LeaderboardState(isLoading: true);
    try {
      final service = ref.read(leaderboardServiceProvider);
      final entries = _isDaily
          ? await service.getDailyTopScores()
          : await service.getTopScores();

      int? rank;
      try {
        final account = ref.read(accountProvider).value;
        if (account != null) {
          rank = _isDaily
              ? await service.getDailyUserRank(account.uid)
              : await service.getUserRank(account.uid);
        }
      } catch (_) {}

      state = LeaderboardState(entries: entries, userRank: rank);
    } catch (e) {
      debugPrint('$_errorLabel fetch error: $e');
      state = LeaderboardState(error: 'Failed to load $_errorLabel');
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
      if (_isDaily) {
        await service.submitDailyScore(
          uid: uid, name: name, score: score,
          cellsRevealed: cellsRevealed, photoUrl: photoUrl,
        );
      } else {
        await service.submitScore(
          uid: uid, name: name, score: score,
          cellsRevealed: cellsRevealed, photoUrl: photoUrl,
        );
      }
      await refresh();
    } catch (e) {
      debugPrint('$_errorLabel submit error: $e');
    }
  }
}

class LeaderboardNotifier extends _LeaderboardNotifierBase {
  @override
  bool get _isDaily => false;
  @override
  String get _errorLabel => 'leaderboard';
}

class DailyLeaderboardNotifier extends _LeaderboardNotifierBase {
  @override
  bool get _isDaily => true;
  @override
  String get _errorLabel => 'daily leaderboard';
}
