import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdService {
  static final AdService instance = AdService.init();
  AdService.init();

  /// Google-тестовые unit-id баннера. В тестовом режиме SDK всегда отдаёт
  /// демонстрационные креативы, поэтому во время разработки политики AdMob
  /// не нарушаются. Для продакшена идентификаторы заменяются на реальные.
  static String get _bannerUnitId => Platform.isAndroid
      ? 'ca-app-pub-3940256099942544/9214589741'
      : 'ca-app-pub-3940256099942544/2435281174';

  /// Результат инициализации: null — ещё не пытались, true/false — итог.
  static bool? _sdkReady;

  /// Идемпотентная инициализация Google Mobile Ads SDK. Возвращает `true`,
  /// если SDK доступен. На неподдерживаемых платформах (desktop/web) попытка
  /// выполняется один раз и запоминается как неуспешная — реклама просто
  /// не показывается, приложение продолжает работать.
  static Future<bool> ensureInitialized() async {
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

  void showBannerAd(
    int width, {
    required void Function(Ad ad)? onAdLoaded,
  }) async {
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null) {
      return;
    }
    unawaited(
      BannerAd(
        adUnitId: _bannerUnitId,
        request: const AdRequest(),
        size: size,
        listener: BannerAdListener(
          onAdLoaded: onAdLoaded,
          onAdFailedToLoad: (ad, err) {
            ad.dispose();
          },
        ),
      ).load(),
    );
  }

  /// Google-тестовые unit-id полноэкранной (interstitial) рекламы.
  static String get _interstitialUnitId => Platform.isAndroid
      ? 'ca-app-pub-3940256099942544/1033173712'
      : 'ca-app-pub-3940256099942544/4411468910';

  /// Предзагружает полноэкранное объявление (Interstitial).
  ///
  /// Возвращает загруженный [InterstitialAd] либо `null`, если реклама
  /// недоступна (нет инициализации SDK, сбой сети, ошибка загрузки).
  /// Вызывающая сторона сама решает, когда и как его показать, — сбой
  /// загрузки не ломает экран.
  Future<InterstitialAd?> loadInterstitial() async {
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
