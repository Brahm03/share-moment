import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase Console orqali yuborilgan background pushlar uchun
}

class PushNotificationService {
  PushNotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenSub;
  StreamSubscription<QuerySnapshot>? _notifSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;

  final Set<String> _shownIds = {};
  bool _initialSnapshotSkipped = false;
  String? _currentUid;
  RemoteMessage? _pendingInitialMessage;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'setlog_activity_channel',
    'Setlog Activity',
    description: 'Likes, comments and new followers',
    importance: Importance.high,
  );

  Future<void> init() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _local.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
    );

    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    // 1. Ilova ochiq turganda FCM Console'dan kelgan xabar
    await _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notif = message.notification;
      if (notif == null) return;

      final title = notif.title?.trim().isNotEmpty == true
          ? notif.title!.trim()
          : 'Setlog';
      final body = notif.body?.trim() ?? '';

      _showBanner(id: message.hashCode, title: title, body: body);
      unawaited(_saveFcmToInbox(message, isRead: false));
    });

    // 2. Ilova fonda turganda push bosib ochilganda
    await _onOpenedSub?.cancel();
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((
      RemoteMessage message,
    ) {
      unawaited(_saveFcmToInbox(message, isRead: false));
    });

    // 3. Ilova butunlay yopiq holatdan push bosib ochilganda
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      if (_currentUid != null) {
        unawaited(_saveFcmToInbox(initial, isRead: false));
      } else {
        _pendingInitialMessage = initial;
      }
    }
  }

  Future<void> bindUser(String uid) async {
    await unbindUser(clearWidget: uid.isEmpty);
    if (uid.isEmpty) return;
    _currentUid = uid;

    if (_pendingInitialMessage != null) {
      final msg = _pendingInitialMessage!;
      _pendingInitialMessage = null;
      unawaited(_saveFcmToInbox(msg, isRead: false));
    }

    try {
      final token = await _messaging.getToken();
      if (token != null) await _saveToken(uid, token);
      _tokenSub = _messaging.onTokenRefresh.listen((t) => _saveToken(uid, t));
    } catch (_) {}

    _initialSnapshotSkipped = false;
    _notifSub = _firestore
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(15)
        .snapshots()
        .listen((snap) {
          final allItems = snap.docs.map(AppNotification.fromDoc).toList();
          unawaited(NativeBridgeService.updateNotificationsWidget(allItems));

          if (!_initialSnapshotSkipped) {
            for (final doc in snap.docs) {
              _shownIds.add(doc.id);
            }
            _initialSnapshotSkipped = true;
            return;
          }

          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.added &&
                !_shownIds.contains(change.doc.id)) {
              _shownIds.add(change.doc.id);
              final item = AppNotification.fromDoc(change.doc);
              if (!item.isRead) {
                _showBanner(
                  id: item.id.hashCode,
                  title: item.actorName,
                  body: item.message,
                );
              }
            }
          }
        });
  }

  Future<void> unbindUser({bool clearWidget = true}) async {
    _currentUid = null;
    await _tokenSub?.cancel();
    await _notifSub?.cancel();
    _tokenSub = null;
    _notifSub = null;
    _shownIds.clear();
    _initialSnapshotSkipped = false;
    if (clearWidget) {
      unawaited(NativeBridgeService.updateNotificationsWidget(const []));
    }
  }

  Future<void> _saveFcmToInbox(
    RemoteMessage message, {
    required bool isRead,
  }) async {
    final uid = _currentUid;
    final notif = message.notification;
    if (uid == null || uid.isEmpty || notif == null) return;

    final title = notif.title?.trim().isNotEmpty == true
        ? notif.title!.trim()
        : 'Setlog';
    final body = notif.body?.trim() ?? '';
    if (body.isEmpty && title == 'Setlog') return;

    final rawId = (message.messageId ?? '${title}_$body'.hashCode.toString())
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final docId = 'fcm_$rawId';

    // Qayta local banner chiqmasligi uchun avval ro'yxatga qo'shamiz
    _shownIds.add(docId);

    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .doc(docId)
          .set({
            'type': NotificationType.system.name,
            'actorUid': '',
            'actorName': title,
            'commentText': body,
            'isRead': isRead,
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _saveToken(String uid, String token) async {
    await _firestore.collection('users').doc(uid).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _showBanner({
    required int id,
    required String title,
    required String body,
  }) async {
    await _local.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }
}