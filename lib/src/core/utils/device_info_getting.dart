import 'dart:io';
import 'dart:ui';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

class DeviceMetadata {
  const DeviceMetadata({
    required this.deviceId,
    required this.deviceName,
    required this.deviceModel,
    required this.osVersion,
    required this.countryCode,
    required this.platform,
  });

  final String deviceId;
  final String deviceName;
  final String deviceModel;
  final String osVersion;
  final String countryCode;
  final String platform;

  Map<String, dynamic> toMap() => {
        'deviceId': deviceId,
        'deviceName': deviceName,
        'deviceModel': deviceModel,
        'osVersion': osVersion,
        'countryCode': countryCode,
        'platform': platform,
      };
}

String _sanitizeDocId(String raw) {
  final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  return cleaned.isEmpty ? 'unknown_device' : cleaned;
}

String _capitalize(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '';
  return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
}

Future<DeviceMetadata> getDeviceMetadata() async {
  final deviceInfo = DeviceInfoPlugin();
  final countryCode =
      PlatformDispatcher.instance.locale.countryCode ?? 'Unknown';

  if (kIsWeb) {
    final web = await deviceInfo.webBrowserInfo;
    final browser = web.browserName.name;
    return DeviceMetadata(
      deviceId: _sanitizeDocId('web_$browser'),
      deviceName: 'Web ($browser)',
      deviceModel: browser,
      osVersion: web.platform ?? 'Web',
      countryCode: countryCode,
      platform: 'web',
    );
  }

  if (Platform.isAndroid) {
    final android = await deviceInfo.androidInfo;
    final brand = _capitalize(android.brand);
    final model = android.model.trim();
    final fullName = brand.isEmpty ? model : '$brand $model';
    final rawId = 'android_${android.brand}_${android.model}_${android.id}';

    return DeviceMetadata(
      deviceId: _sanitizeDocId(rawId),
      deviceName: fullName.isEmpty ? 'Android Device' : fullName,
      deviceModel: model,
      osVersion:
          'Android ${android.version.release} (SDK ${android.version.sdkInt})',
      countryCode: countryCode,
      platform: 'android',
    );
  }

  if (Platform.isIOS) {
    final ios = await deviceInfo.iosInfo;
    final model =
        ios.modelName.isNotEmpty ? ios.modelName : ios.utsname.machine;
    final rawId = 'ios_${ios.identifierForVendor ?? model}';

    return DeviceMetadata(
      deviceId: _sanitizeDocId(rawId),
      deviceName: model.isNotEmpty ? model : ios.name,
      deviceModel: model,
      osVersion: '${ios.systemName} ${ios.systemVersion}',
      countryCode: countryCode,
      platform: 'ios',
    );
  }

  return DeviceMetadata(
    deviceId: _sanitizeDocId(
      '${Platform.operatingSystem}_${Platform.localHostname}',
    ),
    deviceName: Platform.localHostname,
    deviceModel: Platform.operatingSystem,
    osVersion: Platform.operatingSystemVersion,
    countryCode: countryCode,
    platform: Platform.operatingSystem,
  );
}