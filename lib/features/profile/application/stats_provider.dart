import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';
import '../domain/profile_stats.dart';

const _statsKey = 'profile_stats';

/// Persistent lifetime gameplay stats, hydrated from a single prefs key.
final statsProvider = NotifierProvider<StatsNotifier, ProfileStats>(StatsNotifier.new);

class StatsNotifier extends Notifier<ProfileStats> {
  @override
  ProfileStats build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      final raw = prefs.getString(_statsKey);
      if (raw != null) state = ProfileStats.fromJson(raw);
    });
    return const ProfileStats();
  }

  /// Fold a finished game into the lifetime aggregates.
  Future<void> recordGame({
    required int score,
    required int cellsRevealed,
    required int flagsRight,
    required bool isDaily,
  }) async {
    state = state.copyWith(
      totalCellsRevealed: state.totalCellsRevealed + cellsRevealed,
      totalFlagsRight: state.totalFlagsRight + flagsRight,
      highestCellRevealed: cellsRevealed > state.highestCellRevealed
          ? cellsRevealed
          : null,
      highestFlagsRight: flagsRight > state.highestFlagsRight ? flagsRight : null,
      highScore: !isDaily && score > state.highScore ? score : null,
      highestDailyScore: isDaily && score > state.highestDailyScore ? score : null,
    );
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_statsKey, state.toJson());
  }

  /// Clear all stats (on sign-out / account deletion).
  Future<void> reset() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_statsKey);
    state = const ProfileStats();
  }

  /// Merge restored (e.g. cloud) stats into local, keeping the best of each.
  Future<void> restore(ProfileStats remote) async {
    state = state.mergeMax(remote);
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_statsKey, state.toJson());
  }
}
