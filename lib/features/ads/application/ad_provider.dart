import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Rewarded ad unit ID.
///
/// - **iOS**: always Google's official test unit, in both debug and release.
///   There are no current plans to ship on iOS, so there is no real iOS unit.
///   Replace this only when preparing an iOS App Store release.
/// - **Android**: Google's test unit in debug (so we never risk the AdMob
///   account for invalid traffic), the real AdMob rewarded unit in release.
String get _rewardedAdUnitId {
  // iOS: test ads everywhere until an iOS release is actually planned.
  // ponytail: real iOS unit needed only if we ever ship on iOS.
  if (Platform.isIOS) {
    return 'ca-app-pub-3940256099942544/1712485313'; // Google test (iOS)
  }
  // Android debug: Google test rewarded unit.
  if (kDebugMode) {
    return 'ca-app-pub-3940256099942544/5224354917';
  }
  // Android release: real AdMob rewarded unit.
  return 'ca-app-pub-6946489023573110/5276838404';
}

/// Manages a single cached rewarded ad, preloading the next one after each
/// show. All calls are guarded so a failed load (e.g. iOS placeholder) never
/// crashes the app — [isReady] simply stays false.
final rewardedAdProvider = NotifierProvider<RewardedAdNotifier, bool>(
  RewardedAdNotifier.new,
);

class RewardedAdNotifier extends Notifier<bool> {
  RewardedAd? _ad;
  bool _loading = false;

  /// [state] is whether an ad is loaded and ready to show.
  @override
  bool build() {
    _initAndLoad();
    ref.onDispose(() => _ad?.dispose());
    return false;
  }

  Future<void> _initAndLoad() async {
    try {
      await MobileAds.instance.initialize();
    } catch (e) {
      debugPrint('AdMob init failed: $e');
    }
    _load();
  }

  void _load() {
    if (_loading || _ad != null) return;
    _loading = true;
    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _ad = ad;
          _loading = false;
          state = true;
        },
        onAdFailedToLoad: (error) {
          debugPrint('Rewarded ad failed to load: $error');
          _ad = null;
          _loading = false;
          state = false;
        },
      ),
    );
  }

  /// Shows the rewarded ad. Calls [onReward] exactly once if the user earns
  /// the reward. Returns false immediately if no ad is ready.
  Future<bool> showReward(VoidCallback onReward) async {
    final ad = _ad;
    if (ad == null) return false;

    var rewarded = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _ad = null;
        state = false;
        _load(); // preload next
        // Grant the reward only after the ad closes so any resulting UI
        // (e.g. the revive popup) appears once the player is back.
        if (rewarded) onReward();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('Rewarded ad failed to show: $error');
        ad.dispose();
        _ad = null;
        state = false;
        _load();
      },
    );

    await ad.show(
      onUserEarnedReward: (_, _) {
        rewarded = true;
      },
    );
    return rewarded;
  }
}
