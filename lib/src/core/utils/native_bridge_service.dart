import 'package:flutter/services.dart';

class NativeBridgeService {
  static const MethodChannel _channel = MethodChannel(
    'com.momentlab.shareMoments/greeting',
  );

  static Future<String> getNativeGreeting(
    String displayname,
    int followers,
    int following,
    int uploads,
    int totalViews, {
    String? photoUrl,
    String? bannerUrl,
    String? bannerColor,
  }) async {
    try {
      // ! invokeMethod -> request jonatish native code ga
      final String result = await _channel.invokeMethod(
        'getGreeting', // Method name expected by native code
        {
          'displayname': displayname,
          'followers': followers,
          'following': following,
          'uploads': uploads,
          'totalViews': totalViews,
          'photoUrl': photoUrl ?? '',
          'bannerUrl': bannerUrl ?? '',
          'bannerColor': bannerColor ?? '',
        },
      );
      return result;
    } on PlatformException catch (e) {
      return "Failed to get native greeting: '${e.message}'.";
    }
  }
}
