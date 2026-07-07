import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cached [SharedPreferences] instance shared across all providers.
///
/// Using a single provider avoids each notifier calling
/// `SharedPreferences.getInstance()` independently and removes the
/// fragile `late final Future<void> _loaded` pattern.
final sharedPrefsProvider = FutureProvider<SharedPreferences>((ref) {
  return SharedPreferences.getInstance();
});
