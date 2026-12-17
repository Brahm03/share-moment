import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdService {
  static final AdService instance = AdService.init();
  AdService.init();

  // Relizdan oldin haqiqiy AdMob unit ID'lariga almashtiring.
  static const String _androidBannerId = String.fromEnvironment(
    'ADMOB_ANDROID_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/9214589741',
  );
  static const String _iosBannerId = String.fromEnvironment(
    'ADMOB_IOS_BANNER_ID',
    defaultValue: 'ca-app-pub-3940256099942544/2435281174',
  );

  Future<void> showBannerAd(
    int width, {
    required void Function(Ad ad)? onAdLoaded,
  }) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;

    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null) return;

    unawaited(
      BannerAd(
        adUnitId: Platform.isAndroid ? _androidBannerId : _iosBannerId,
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
}
