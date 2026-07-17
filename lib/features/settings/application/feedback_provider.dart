import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/prefs_provider.dart';

/// Distinct in-game feedback events. Each maps to a haptic pattern and an
/// optional sound asset under `assets/sfx/`.
enum FeedbackEvent { reveal, flag, powerUp, lifeSaved, explosion, gameOver }

const _soundKey = 'sfx_enabled';
const _hapticsKey = 'haptics_enabled';
const _revealOnTapKey = 'reveal_on_tap';

/// Whether a single tap reveals a cell (long-press flags) instead of the
/// default double-tap-to-reveal / single-tap-to-flag scheme. Persisted,
/// defaults to off (keeps the original control scheme).
final revealOnTapProvider = NotifierProvider<RevealOnTapNotifier, bool>(
  RevealOnTapNotifier.new,
);

class RevealOnTapNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = prefs.getBool(_revealOnTapKey) ?? false;
    });
    return false;
  }

  Future<void> set(bool value) async {
    state = value;
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_revealOnTapKey, value);
  }
}

/// Whether sound effects are enabled. Persisted, defaults to on.
final soundEnabledProvider = NotifierProvider<SoundEnabledNotifier, bool>(
  SoundEnabledNotifier.new,
);

class SoundEnabledNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = prefs.getBool(_soundKey) ?? true;
    });
    return true;
  }

  Future<void> set(bool value) async {
    state = value;
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_soundKey, value);
  }
}

/// Whether haptic feedback is enabled. Persisted, defaults to on.
final hapticsEnabledProvider = NotifierProvider<HapticsEnabledNotifier, bool>(
  HapticsEnabledNotifier.new,
);

class HapticsEnabledNotifier extends Notifier<bool> {
  @override
  bool build() {
    ref.read(sharedPrefsProvider.future).then((prefs) {
      state = prefs.getBool(_hapticsKey) ?? true;
    });
    return true;
  }

  Future<void> set(bool value) async {
    state = value;
    final prefs = await ref.read(sharedPrefsProvider.future);
    await prefs.setBool(_hapticsKey, value);
  }
}

/// Fires haptic + sound for game events, gated by the two toggles.
///
/// Sound files are optional: a missing asset is swallowed so the system
/// works before real `.wav` files are dropped into `assets/sfx/`.
final feedbackProvider = Provider<FeedbackController>(FeedbackController.new);

class FeedbackController {
  FeedbackController(this._ref);

  final Ref _ref;
  AudioPlayer? _player;

  void fire(FeedbackEvent event) {
    if (_ref.read(hapticsEnabledProvider)) _haptic(event);
    if (_ref.read(soundEnabledProvider)) _sound(event);
  }

  void _haptic(FeedbackEvent event) {
    switch (event) {
      case FeedbackEvent.reveal:
        HapticFeedback.selectionClick();
      case FeedbackEvent.flag:
        HapticFeedback.lightImpact();
      case FeedbackEvent.powerUp:
      case FeedbackEvent.lifeSaved:
        HapticFeedback.mediumImpact();
      case FeedbackEvent.explosion:
      case FeedbackEvent.gameOver:
        HapticFeedback.heavyImpact();
    }
  }

  void _sound(FeedbackEvent event) {
    final asset = switch (event) {
      FeedbackEvent.reveal => 'sfx/reveal.wav',
      FeedbackEvent.flag => 'sfx/flag.wav',
      FeedbackEvent.powerUp => 'sfx/powerup.wav',
      FeedbackEvent.lifeSaved => 'sfx/powerup.wav',
      FeedbackEvent.explosion => 'sfx/explosion.wav',
      FeedbackEvent.gameOver => 'sfx/gameover.wav',
    };
    // ponytail: missing asset is fine — no sound files shipped yet.
    final player = _player ??= AudioPlayer(playerId: 'sfx');
    player.play(AssetSource(asset)).catchError((Object e) {
      if (kDebugMode) debugPrint('sfx skipped ($asset): $e');
    });
  }
}
