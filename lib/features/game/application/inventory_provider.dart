import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';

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

  Future<void> _persist() async {
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setInt(_hintsKey, state.hints);
    await prefs.setInt(_livesKey, state.lives);
  }
}
