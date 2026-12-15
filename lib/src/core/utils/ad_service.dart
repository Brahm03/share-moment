import 'dart:async';
import 'dart:io';

import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdService {
  static final AdService instance = AdService.init();
  AdService.init();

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
        adUnitId: Platform.isAndroid
            ? "ca-app-pub-3940256099942544/9214589741"
            : "ca-app-pub-3940256099942544/2435281174",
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
