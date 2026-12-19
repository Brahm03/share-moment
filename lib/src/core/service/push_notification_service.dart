import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

enum NotificationRouteKind { chat, post, profile, inbox }

class NotificationRouteTarget {
  const NotificationRouteTarget._({
    required this.kind,
    this.conversationId,
    this.postId,
    this.actorUid,
  });

  const NotificationRouteTarget.chat(String conversationId)
      : this._(kind: NotificationRouteKind.chat, conversationId: conversationId);

  const NotificationRouteTarget.post(String postId)
      : this._(kind: NotificationRouteKind.post, postId: postId);

  const NotificationRouteTarget.profile(String actorUid)
      : this._(kind: NotificationRouteKind.profile, actorUid: actorUid);

  const NotificationRouteTarget.inbox()
      : this._(kind: NotificationRouteKind.inbox);

  final NotificationRouteKind kind;
  final String? conversationId;
  final String? postId;
  final String? actorUid;
}

class PushNotificationService {
  PushNotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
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
  NotificationRouteTarget? _pendingTarget;
  RemoteMessage? _pendingInitialMessage;

  void Function(ChatConversation conversation)? onOpenChat;
  void Function(String postId)? onOpenPost;
  void Function(String uid)? onOpenProfile;
  void Function()? onOpenNotifications;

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

  void setEnabled(bool enabled) => _enabled = enabled;

  void setActiveConversation(String conversationId) =>
      _activeConversationId = conversationId;

  void clearActiveConversation(String conversationId) {
    if (_activeConversationId == conversationId) _activeConversationId = null;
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

    await _onMessageSub?.cancel();
    _onMessageSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final target = _targetFromData(message.data);
      if (target.kind == NotificationRouteKind.chat &&
          target.conversationId != null) {
        if (!_enabled || _activeConversationId == target.conversationId) return;
        final notif = message.notification;
        final title = notif?.title?.trim().isNotEmpty == true
            ? notif!.title!.trim()
            : (message.data['senderName']?.toString() ?? 'New message');
        final body = notif?.body?.trim().isNotEmpty == true
            ? notif!.body!.trim()
            : (message.data['text']?.toString() ?? '');
        _showBanner(
          id: target.conversationId!.hashCode,
          title: title,
          body: body,
          channel: _chatChannel,
          payload: _encodePayload(target),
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
          payload: _encodePayload(target),
        );
      }
      unawaited(_saveFcmToInbox(message, isRead: false));
    });

    await _onOpenedSub?.cancel();
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final target = _targetFromData(message.data);
      if (target.kind != NotificationRouteKind.chat) {
        unawaited(_saveFcmToInbox(message, isRead: false));
      }
      unawaited(_dispatchTarget(target));
    });

    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      final target = _targetFromData(initial.data);
      if (target.kind != NotificationRouteKind.chat) {
        _pendingInitialMessage = initial;
      }
      _pendingTarget = target;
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

    if (_pendingTarget != null) {
      final target = _pendingTarget!;
      _pendingTarget = null;
      unawaited(
        Future<void>.delayed(
          const Duration(milliseconds: 350),
          () => _dispatchTarget(target),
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
                  payload: _encodePayload(_targetFromNotification(item)),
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

            final isIncoming = conv.lastSenderUid.isNotEmpty &&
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
                payload: _encodePayload(NotificationRouteTarget.chat(conv.id)),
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
    final target = _decodePayload(response.payload ?? '');
    unawaited(_dispatchTarget(target));
  }

  NotificationRouteTarget _targetFromNotification(AppNotification item) {
    final postId = (item.postId ?? '').trim();
    if ((item.type == NotificationType.like ||
            item.type == NotificationType.comment ||
            item.type == NotificationType.share) &&
        postId.isNotEmpty) {
      return NotificationRouteTarget.post(postId);
    }
    if (item.actorUid.trim().isNotEmpty) {
      return NotificationRouteTarget.profile(item.actorUid.trim());
    }
    return const NotificationRouteTarget.inbox();
  }

  NotificationRouteTarget _targetFromData(Map<String, dynamic> data) {
    final type = (data['type']?.toString() ?? '').toLowerCase();
    final convId = (data['conversationId']?.toString() ?? '').trim();
    final postId = (data['postId']?.toString() ?? '').trim();
    final actorUid = (data['actorUid']?.toString() ?? '').trim();

    if (type == 'chat' && convId.isNotEmpty) {
      return NotificationRouteTarget.chat(convId);
    }
    if ((type == 'like' || type == 'comment' || type == 'share') &&
        postId.isNotEmpty) {
      return NotificationRouteTarget.post(postId);
    }
    if (actorUid.isNotEmpty) {
      return NotificationRouteTarget.profile(actorUid);
    }
    return const NotificationRouteTarget.inbox();
  }

  String _encodePayload(NotificationRouteTarget target) {
    return switch (target.kind) {
      NotificationRouteKind.chat => 'chat:${target.conversationId ?? ''}',
      NotificationRouteKind.post => 'post:${target.postId ?? ''}',
      NotificationRouteKind.profile => 'profile:${target.actorUid ?? ''}',
      NotificationRouteKind.inbox => 'inbox',
    };
  }

  NotificationRouteTarget _decodePayload(String raw) {
    if (raw.startsWith('chat:')) {
      final id = raw.substring(5).trim();
      if (id.isNotEmpty) return NotificationRouteTarget.chat(id);
    } else if (raw.startsWith('post:')) {
      final id = raw.substring(5).trim();
      if (id.isNotEmpty) return NotificationRouteTarget.post(id);
    } else if (raw.startsWith('profile:')) {
      final id = raw.substring(8).trim();
      if (id.isNotEmpty) return NotificationRouteTarget.profile(id);
    }
    return const NotificationRouteTarget.inbox();
  }

  Future<void> _dispatchTarget(NotificationRouteTarget target) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      _pendingTarget = target;
      return;
    }

    switch (target.kind) {
      case NotificationRouteKind.chat:
        final convId = target.conversationId ?? '';
        if (convId.isEmpty || _activeConversationId == convId) return;
        final handler = onOpenChat;
        if (handler == null) {
          _pendingTarget = target;
          return;
        }
        try {
          final doc =
              await _firestore.collection('conversations').doc(convId).get();
          if (!doc.exists) return;
          handler(ChatConversation.fromDoc(doc, uid));
        } catch (_) {}
      case NotificationRouteKind.post:
        final postId = target.postId ?? '';
        final handler = onOpenPost;
        if (postId.isEmpty || handler == null) {
          _pendingTarget = target;
          return;
        }
        handler(postId);
      case NotificationRouteKind.profile:
        final actorUid = target.actorUid ?? '';
        final handler = onOpenProfile;
        if (actorUid.isEmpty || handler == null) {
          _pendingTarget = target;
          return;
        }
        handler(actorUid);
      case NotificationRouteKind.inbox:
        onOpenNotifications?.call();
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
    _shownIds.add(docId);

    final rawType = (message.data['type']?.toString() ?? 'system').toLowerCase();
    final type = NotificationType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => NotificationType.system,
    );
    final postId = (message.data['postId']?.toString() ?? '').trim();
    final actorUid = (message.data['actorUid']?.toString() ?? '').trim();

    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .doc(docId)
          .set({
            'type': type.name,
            'actorUid': actorUid,
            'actorName': title,
            if (postId.isNotEmpty) 'postId': postId,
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
