import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hintsKey = 'inventory_hints';
const _livesKey = 'inventory_lives';

/// Persistent player inventory for hints and extra lives.
///
/// These persist across games and are independent of any single game's
/// state. Power-ups collected in-game are added here, and future IAP
/// will also add to these counts.
final inventoryProvider =
    StateNotifierProvider<InventoryNotifier, InventoryState>((ref) {
  return InventoryNotifier();
});

class InventoryState {
  const InventoryState({this.hints = 0, this.lives = 0});

  final int hints;
  final int lives;

  InventoryState copyWith({int? hints, int? lives}) => InventoryState(
        hints: hints ?? this.hints,
        lives: lives ?? this.lives,
      );
}

class InventoryNotifier extends StateNotifier<InventoryState> {
  InventoryNotifier() : super(const InventoryState()) {
    _loaded = _load();
  }

  late final Future<void> _loaded;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = InventoryState(
      hints: prefs.getInt(_hintsKey) ?? 0,
      lives: prefs.getInt(_livesKey) ?? 0,
    );
  }

  /// Add hints (from in-game collection or IAP).
  Future<void> addHints(int count) async {
    await _loaded;
    state = state.copyWith(hints: state.hints + count);
    await _persist();
  }

  /// Add lives (from in-game collection or IAP).
  Future<void> addLives(int count) async {
    await _loaded;
    state = state.copyWith(lives: state.lives + count);
    await _persist();
  }

  /// Consume one hint. Returns false if none available.
  Future<bool> useHint() async {
    await _loaded;
    if (state.hints <= 0) return false;
    state = state.copyWith(hints: state.hints - 1);
    await _persist();
    return true;
  }

  /// Consume one life. Returns false if none available.
  Future<bool> useLife() async {
    await _loaded;
    if (state.lives <= 0) return false;
    state = state.copyWith(lives: state.lives - 1);
    await _persist();
    return true;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_hintsKey, state.hints);
    await prefs.setInt(_livesKey, state.lives);
  }
}
