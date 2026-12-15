import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase Console yoki server orqali yuborilgan background pushlar uchun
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
  StreamSubscription<QuerySnapshot>? _chatSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;

  final Set<String> _shownIds = {};
  final Map<String, int> _chatUnreadCounts = {};

  bool _initialSnapshotSkipped = false;
  bool _initialChatsSkipped = false;
  bool _enabled = true;

  String? _currentUid;
  String? _activeConversationId;
  String? _pendingChatId;
  RemoteMessage? _pendingInitialMessage;

  /// Chat bildirishnomasi bosilganda `MainApp` orqali `ChatRoomScreen` ni ochadi.
  void Function(ChatConversation conversation)? onOpenChat;

  static const AndroidNotificationChannel _activityChannel =
      AndroidNotificationChannel(
        'setlog_activity_channel',
        'Setlog Activity',
        description: 'Likes, comments and new followers',
        importance: Importance.high,
      );

  static const AndroidNotificationChannel _chatChannel =
      AndroidNotificationChannel(
        'setlog_chat_channel',
        'Setlog Messages',
        description: 'Direct messages from friends',
        importance: Importance.high,
      );

  /// Settings'dagi "Push Notifications" holatini sinxronlaydi.
  void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  /// Foydalanuvchi ayni damda qaysi chat ichida turganini belgilaydi
  /// (o'sha chat uchun ortiqcha banner chiqmasligi uchun).
  void setActiveConversation(String conversationId) {
    _activeConversationId = conversationId;
  }

  void clearActiveConversation(String conversationId) {
    if (_activeConversationId == conversationId) {
      _activeConversationId = null;
    }
  }

  Future<void> init() async {
    await _messaging.requestPermission(alert: true, badge: true, sound: true);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    await _local.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );

    final androidPlugin = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_activityChannel);
    await androidPlugin?.createNotificationChannel(_chatChannel);

    // 1. Ilova ochiq turganda FCM orqali kelgan push
    await _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final chatId = _extractChatId(message);
      if (chatId != null) {
        if (!_enabled || _activeConversationId == chatId) return;
        final notif = message.notification;
        final title = notif?.title?.trim().isNotEmpty == true
            ? notif!.title!.trim()
            : (message.data['senderName']?.toString() ?? 'New message');
        final body = notif?.body?.trim().isNotEmpty == true
            ? notif!.body!.trim()
            : (message.data['text']?.toString() ?? '');
        _showBanner(
          id: chatId.hashCode,
          title: title,
          body: body,
          channel: _chatChannel,
          payload: 'chat:$chatId',
        );
        return;
      }

      final notif = message.notification;
      if (notif == null) return;

      final title = notif.title?.trim().isNotEmpty == true
          ? notif.title!.trim()
          : 'Setlog';
      final body = notif.body?.trim() ?? '';

      if (_enabled) {
        _showBanner(
          id: message.hashCode,
          title: title,
          body: body,
          channel: _activityChannel,
        );
      }
      unawaited(_saveFcmToInbox(message, isRead: false));
    });

    // 2. Ilova fonda turganda push bosib ochilganda
    await _onOpenedSub?.cancel();
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((
      RemoteMessage message,
    ) {
      final chatId = _extractChatId(message);
      if (chatId != null) {
        unawaited(_handleOpenChat(chatId));
        return;
      }
      unawaited(_saveFcmToInbox(message, isRead: false));
    });

    // 3. Ilova butunlay yopiq holatdan push bosib ochilganda
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      final chatId = _extractChatId(initial);
      if (chatId != null) {
        if (_currentUid != null && onOpenChat != null) {
          unawaited(_handleOpenChat(chatId));
        } else {
          _pendingChatId = chatId;
        }
      } else if (_currentUid != null) {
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

    if (_pendingChatId != null) {
      final chatId = _pendingChatId!;
      _pendingChatId = null;
      unawaited(
        Future<void>.delayed(
          const Duration(milliseconds: 350),
          () => _handleOpenChat(chatId),
        ),
      );
    }

    try {
      final token = await _messaging.getToken();
      if (token != null) await _saveToken(uid, token);
      _tokenSub = _messaging.onTokenRefresh.listen((t) => _saveToken(uid, t));
    } catch (_) {}

    _watchActivityNotifications(uid);
    _watchChatMessages(uid);
  }

  void _watchActivityNotifications(String uid) {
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
              if (!item.isRead && _enabled) {
                _showBanner(
                  id: item.id.hashCode,
                  title: item.actorName,
                  body: item.message,
                  channel: _activityChannel,
                );
              }
            }
          }
        }, onError: (_) {});
  }

  void _watchChatMessages(String uid) {
    _initialChatsSkipped = false;
    _chatUnreadCounts.clear();

    _chatSub = _firestore
        .collection('conversations')
        .where('participants', arrayContains: uid)
        .snapshots()
        .listen((snap) {
          if (!_initialChatsSkipped) {
            for (final doc in snap.docs) {
              final conv = ChatConversation.fromDoc(doc, uid);
              _chatUnreadCounts[conv.id] = conv.unreadCount;
            }
            _initialChatsSkipped = true;
            return;
          }

          for (final change in snap.docChanges) {
            if (change.type == DocumentChangeType.removed) {
              _chatUnreadCounts.remove(change.doc.id);
              continue;
            }

            final conv = ChatConversation.fromDoc(change.doc, uid);
            final prevUnread = _chatUnreadCounts[conv.id] ?? 0;
            _chatUnreadCounts[conv.id] = conv.unreadCount;

            final isIncoming =
                conv.lastSenderUid.isNotEmpty &&
                conv.lastSenderUid != uid &&
                conv.unreadCount > prevUnread;

            if (isIncoming && _enabled && _activeConversationId != conv.id) {
              final other = conv.otherThan(uid);
              final preview = conv.lastMessage.trim().isNotEmpty
                  ? conv.lastMessage.trim()
                  : 'New message';

              _showBanner(
                id: conv.id.hashCode,
                title: other.displayName,
                body: preview,
                channel: _chatChannel,
                payload: 'chat:${conv.id}',
              );
            }
          }
        }, onError: (_) {});
  }

  Future<void> unbindUser({bool clearWidget = true}) async {
    _currentUid = null;
    _activeConversationId = null;
    await _tokenSub?.cancel();
    await _notifSub?.cancel();
    await _chatSub?.cancel();
    _tokenSub = null;
    _notifSub = null;
    _chatSub = null;
    _shownIds.clear();
    _chatUnreadCounts.clear();
    _initialSnapshotSkipped = false;
    _initialChatsSkipped = false;
    if (clearWidget) {
      unawaited(NativeBridgeService.updateNotificationsWidget(const []));
    }
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload ?? '';
    if (payload.startsWith('chat:')) {
      final conversationId = payload.substring(5).trim();
      if (conversationId.isNotEmpty) {
        unawaited(_handleOpenChat(conversationId));
      }
    }
  }

  Future<void> _handleOpenChat(String conversationId) async {
    if (conversationId.isEmpty || _activeConversationId == conversationId) {
      return;
    }

    final uid = _currentUid;
    final handler = onOpenChat;
    if (uid == null || uid.isEmpty || handler == null) {
      _pendingChatId = conversationId;
      return;
    }

    try {
      final doc = await _firestore
          .collection('conversations')
          .doc(conversationId)
          .get();
      if (!doc.exists) return;
      final conversation = ChatConversation.fromDoc(doc, uid);
      handler(conversation);
    } catch (_) {}
  }

  String? _extractChatId(RemoteMessage message) {
    final type = message.data['type']?.toString().toLowerCase();
    final id = message.data['conversationId']?.toString().trim();
    if (type == 'chat' && id != null && id.isNotEmpty) return id;
    return null;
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
    required AndroidNotificationChannel channel,
    String? payload,
  }) async {
    await _local.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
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