import 'package:flutter/services.dart';
import 'package:share_moment/src/core/models/app_notification.dart';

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
      final String result = await _channel.invokeMethod(
        'getGreeting',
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

  static Future<void> updateNotificationsWidget(
    List<AppNotification> notifications,
  ) async {
    try {
      final unreadCount = notifications.where((n) => !n.isRead).length;
      final topItems = notifications.take(3).map((n) {
        final time = _formatShortTime(n.createdAt);
        return {
          'actorName': n.actorName,
          'message': n.message,
          'meta': time.isEmpty ? n.tag : '$time · ${n.tag}',
          'isRead': n.isRead,
        };
      }).toList();

      await _channel.invokeMethod('updateNotificationsWidget', {
        'unreadCount': unreadCount,
        'items': topItems,
      });
    } catch (_) {
      // iOS yoki kanal tayyor bo'lmagan holatda ilova qulamasligi uchun
    }
  }

  /// Переключает иконку приложения на рабочем столе под выбранный стиль
  /// логотипа и сохраняет выбор в локальном кеше устройства.
  static Future<void> setAppIcon(String iconKey) async {
    try {
      await _channel.invokeMethod('setAppIcon', {'iconKey': iconKey});
    } catch (_) {
      // Платформа не умеет менять иконку — не роняем приложение.
    }
  }

  /// Читает сохранённый ключ иконки из локального кеша устройства.
  static Future<String?> getAppIcon() async {
    try {
      return await _channel.invokeMethod<String>('getAppIcon');
    } catch (_) {
      return null;
    }
  }

  static String _formatShortTime(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final isToday =
        now.year == dt.year && now.month == dt.month && now.day == dt.day;
    if (isToday) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    final dd = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$dd.$mo';
  }
}