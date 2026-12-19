import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdService {
  static final AdService instance = AdService.init();
  AdService.init();

  static const String _androidBannerId = String.fromEnvironment(
    'ADMOB_ANDROID_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/9214589741',
  );
  static const String _iosBannerId = String.fromEnvironment(
    'ADMOB_IOS_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/2435281174',
  );

  static const String _androidInterstitialId = String.fromEnvironment(
    'ADMOB_ANDROID_INTERSTITIAL_ID',
    defaultValue: 'ca-app-pub-3940256099942544/1033173712',
  );
  static const String _iosInterstitialId = String.fromEnvironment(
    'ADMOB_IOS_INTERSTITIAL_ID',
    defaultValue: 'ca-app-pub-3940256099942544/4411468910',
  );

  static String get _bannerUnitId =>
      Platform.isAndroid ? _androidBannerId : _iosBannerId;

  static String get _interstitialUnitId =>
      Platform.isAndroid ? _androidInterstitialId : _iosInterstitialId;

  static bool? _sdkReady;

  static bool get _isMobileSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<bool> ensureInitialized() async {
    if (!_isMobileSupported) return false;
    final cached = _sdkReady;
    if (cached != null) return cached;
    try {
      await MobileAds.instance.initialize();
      _sdkReady = true;
    } catch (e) {
      debugPrint('AdMob unavailable on this platform: $e');
      _sdkReady = false;
    }
    return _sdkReady!;
  }

  Future<BannerAd?> loadBannerAd(
    int width, {
    required void Function(Ad ad) onAdLoaded,
    void Function(LoadAdError error)? onAdFailed,
  }) async {
    if (!_isMobileSupported || width <= 0) return null;
    if (!await ensureInitialized()) return null;

    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null) return null;

    final completer = Completer<BannerAd?>();
    late final BannerAd ad;
    ad = BannerAd(
      adUnitId: _bannerUnitId,
      request: const AdRequest(),
      size: size,
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          onAdLoaded(loadedAd);
          if (!completer.isCompleted) completer.complete(ad);
        },
        onAdFailedToLoad: (failedAd, err) {
          debugPrint('Banner ad failed: code=${err.code} msg=${err.message}');
          failedAd.dispose();
          onAdFailed?.call(err);
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    await ad.load();
    return completer.future;
  }

  Future<InterstitialAd?> loadInterstitial() async {
    if (!_isMobileSupported) return null;
    if (!await ensureInitialized()) return null;

    final completer = Completer<InterstitialAd?>();
    InterstitialAd.load(
      adUnitId: _interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (!completer.isCompleted) completer.complete(ad);
        },
        onAdFailedToLoad: (error) {
          debugPrint(
            'Reels interstitial ad failed: code=${error.code} '
            'msg=${error.message}',
          );
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );
    return completer.future;
  }
}
