import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';
import '../../account/application/account_provider.dart';
import '../../leaderboard/application/leaderboard_provider.dart';

const _hintsKey = 'inventory_hints';
const _livesKey = 'inventory_lives';

/// Persistent player inventory for hints and extra lives.
///
/// These persist across games and are independent of any single game's
/// state. Power-ups collected in-game are added here, and future IAP
/// will also add to these counts.
final inventoryProvider = NotifierProvider<InventoryNotifier, InventoryState>(
  InventoryNotifier.new,
);

class InventoryState {
  const InventoryState({this.hints = 0, this.lives = 0});

  final int hints;
  final int lives;

  InventoryState copyWith({int? hints, int? lives}) =>
      InventoryState(hints: hints ?? this.hints, lives: lives ?? this.lives);
}

class InventoryNotifier extends Notifier<InventoryState> {
  @override
  InventoryState build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = InventoryState(
        hints: prefs.getInt(_hintsKey) ?? 0,
        lives: prefs.getInt(_livesKey) ?? 0,
      );
    });
    return const InventoryState();
  }

  /// Add hints (from in-game collection or IAP).
  Future<void> addHints(int count) async {
    state = state.copyWith(hints: state.hints + count);
    await _persist();
  }

  /// Add lives (from in-game collection or IAP).
  Future<void> addLives(int count) async {
    state = state.copyWith(lives: state.lives + count);
    await _persist();
  }

  /// Consume one hint. Returns false if none available.
  Future<bool> useHint() async {
    if (state.hints <= 0) return false;
    state = state.copyWith(hints: state.hints - 1);
    await _persist();
    return true;
  }

  /// Consume one life. Returns false if none available.
  Future<bool> useLife() async {
    if (state.lives <= 0) return false;
    state = state.copyWith(lives: state.lives - 1);
    await _persist();
    return true;
  }

  /// Reset inventory to zero (e.g. on sign-out or account deletion).
  Future<void> reset() async {
    state = const InventoryState();
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.remove(_hintsKey);
    await prefs.remove(_livesKey);
  }

  /// Restore inventory to specific values (e.g. from Firestore on account switch).
  Future<void> restore({required int hints, required int lives}) async {
    state = InventoryState(hints: hints, lives: lives);
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setInt(_hintsKey, state.hints);
    await prefs.setInt(_livesKey, state.lives);

    // ponytail: fire-and-forget sync to Firestore, best-effort
    _syncToFirestore();
  }

  void _syncToFirestore() {
    final uid = ref.read(accountProvider).value?.uid;
    if (uid == null) return;
    // Fire-and-forget; a failed write must not surface as an uncaught async
    // error. Inventory is re-synced on the next change and on account switch.
    ref
        .read(leaderboardServiceProvider)
        .syncInventory(uid, hints: state.hints, lives: state.lives)
        .catchError((Object e) => debugPrint('inventory sync skipped: $e'));
  }
}
