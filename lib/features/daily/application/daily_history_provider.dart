import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';
import '../../account/application/account_provider.dart';
import '../../leaderboard/application/leaderboard_provider.dart';
import '../domain/daily_history.dart';

const _historyKey = 'daily_history';

final dailyHistoryProvider = NotifierProvider<DailyHistoryNotifier, DailyHistory>(
  DailyHistoryNotifier.new,
);

class DailyHistoryNotifier extends Notifier<DailyHistory> {
  @override
  DailyHistory build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      final raw = prefs.getString(_historyKey);
      if (raw != null) state = DailyHistory.fromJson(raw);
    });
    return const DailyHistory();
  }

  Future<void> recordPlay() async {
    final today = DailyHistory.todayKey;
    if (!state.entries.containsKey(today)) {
      state = DailyHistory({...state.entries, today: 0});
      await _persist();
      await _sync();
    }
  }

  Future<void> recordComplete(int score) async {
    final today = DailyHistory.todayKey;
    state = DailyHistory({...state.entries, today: score});
    await _persist();
    await _sync();
  }

  Future<void> restore(DailyHistory remote) async {
    state = state.mergeMax(remote);
    await _persist();
  }

  Future<void> reset() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_historyKey);
    state = const DailyHistory();
  }

  Future<void> _persist() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setString(_historyKey, state.toJson());
  }

  Future<void> _sync() async {
    try {
      final account = ref.read(accountProvider).value;
      if (account == null || account.isAnonymous) return;
      await ref.read(leaderboardServiceProvider).syncDailyHistory(account.uid, state);
    } catch (e) {
      debugPrint('daily history sync failed: $e');
    }
  }
}
