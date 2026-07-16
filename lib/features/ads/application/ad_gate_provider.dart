import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';

/// Rewarded-ad reward types that are rate-limited per day.
enum AdReward { revive, shopLife, shopHint }

/// Daily quota per reward type.
const _limits = {AdReward.revive: 5, AdReward.shopLife: 3, AdReward.shopHint: 3};

String _keyFor(AdReward reward) => 'ad_gate_${reward.name}';
const _dateKey = 'ad_gate_date';

/// Tracks how many rewarded ads of each type were consumed today.
/// Counters reset when the local calendar date changes.
final adGateProvider = NotifierProvider<AdGateNotifier, Map<AdReward, int>>(
  AdGateNotifier.new,
);

class AdGateNotifier extends Notifier<Map<AdReward, int>> {
  @override
  Map<AdReward, int> build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      final today = _todayStamp();
      if (prefs.getInt(_dateKey) != today) {
        // New day — clear all counters.
        for (final r in AdReward.values) {
          prefs.remove(_keyFor(r));
        }
        prefs.setInt(_dateKey, today);
        state = {for (final r in AdReward.values) r: 0};
        return;
      }
      state = {
        for (final r in AdReward.values) r: prefs.getInt(_keyFor(r)) ?? 0,
      };
    });
    return {for (final r in AdReward.values) r: 0};
  }

  /// Whether the user still has quota left for [reward] today.
  bool canUse(AdReward reward) => (state[reward] ?? 0) < _limits[reward]!;

  /// Remaining uses for [reward] today.
  int remaining(AdReward reward) => _limits[reward]! - (state[reward] ?? 0);

  /// Record one consumed reward and persist the new count.
  Future<void> record(AdReward reward) async {
    state = {...state, reward: (state[reward] ?? 0) + 1};
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setInt(_dateKey, _todayStamp());
    await prefs.setInt(_keyFor(reward), state[reward]!);
  }

  /// Compact yyyymmdd stamp of the local date.
  static int _todayStamp() {
    final now = DateTime.now();
    return now.year * 10000 + now.month * 100 + now.day;
  }
}
