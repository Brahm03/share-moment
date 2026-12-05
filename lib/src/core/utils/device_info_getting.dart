import 'dart:io';
import 'dart:ui';

import 'package:device_info_plus/device_info_plus.dart';

class DeviceMetadata {
  const DeviceMetadata({
    required this.deviceName,
    required this.deviceModel,
    required this.osVersion,
    required this.countryCode,
  });

  final String deviceName;
  final String deviceModel;
  final String osVersion;
  final String countryCode;

  Map<String, dynamic> toMap() => {
        'deviceName': deviceName,
        'deviceModel': deviceModel,
        'osVersion': osVersion,
        'countryCode': countryCode,
      };
}

Future<DeviceMetadata> getDeviceMetadata() async {
  final deviceInfo = DeviceInfoPlugin();
  final countryCode =
      PlatformDispatcher.instance.locale.countryCode ?? 'Unknown';

  if (Platform.isAndroid) {
    final android = await deviceInfo.androidInfo;
    return DeviceMetadata(
      deviceName: '${android.brand} ${android.model}',
      deviceModel: android.model,
      osVersion: 'Android ${android.version.release} (SDK ${android.version.sdkInt})',
      countryCode: countryCode,
    );
  }

  if (Platform.isIOS) {
    final ios = await deviceInfo.iosInfo;
    return DeviceMetadata(
      deviceName: ios.name,
      // `modelName` returns e.g. "iPhone 16 Pro" (falls back to utsname.machine)
      deviceModel: ios.modelName.isNotEmpty ? ios.modelName : ios.utsname.machine,
      osVersion: '${ios.systemName} ${ios.systemVersion}',
      countryCode: countryCode,
    );
  }

  return DeviceMetadata(
    deviceName: Platform.localHostname,
    deviceModel: Platform.operatingSystem,
    osVersion: Platform.operatingSystemVersion,
    countryCode: countryCode,
  );
}