import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

/// Resolves a human-readable "device model (+ OS)" label for the stamp.
///
/// Works on mobile, desktop and web; falls back to a neutral label when the
/// platform is unknown or the plugin throws.
class DeviceInfoService {
  const DeviceInfoService();

  Future<String> deviceLabel() async {
    final plugin = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final info = await plugin.webBrowserInfo;
        return info.browserName.name;
      }

      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final info = await plugin.androidInfo;
          return '${info.manufacturer} ${info.model} · Android ${info.version.release}';
        case TargetPlatform.iOS:
          final info = await plugin.iosInfo;
          return '${info.utsname.machine} · iOS ${info.systemVersion}';
        case TargetPlatform.windows:
          final info = await plugin.windowsInfo;
          return '${info.productName} · Windows ${info.releaseId}';
        case TargetPlatform.macOS:
          final info = await plugin.macOsInfo;
          return '${info.model} · macOS ${info.osRelease}';
        case TargetPlatform.linux:
          final info = await plugin.linuxInfo;
          return '${info.name} · Linux';
        case TargetPlatform.fuchsia:
          return 'Fuchsia';
      }
    } catch (_) {
      // Плагин может быть недоступен на некоторых платформах.
    }
    return 'Unknown device';
  }
}
