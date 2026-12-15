import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/service/cloudflare_push_service.dart';

class NotificationRepository {
  NotificationRepository({
    FirebaseFirestore? firestore,
    CloudflarePushService? pushService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _pushService = pushService ??
            CloudflarePushService(
              firestore: firestore ?? FirebaseFirestore.instance,
            );

  final FirebaseFirestore _firestore;
  final CloudflarePushService _pushService;

  CollectionReference _notifCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('notifications');

  Stream<List<AppNotification>> watchNotifications(
    String uid, {
    int limit = 50,
  }) {
    if (uid.isEmpty) return Stream.value(const []);
    return _notifCol(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(AppNotification.fromDoc).toList());
  }

  Stream<int> watchUnreadCount(String uid) {
    if (uid.isEmpty) return Stream.value(0);
    return _notifCol(uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  Future<void> markAsRead(String uid, String notifId) async {
    if (uid.isEmpty || notifId.isEmpty) return;
    await _notifCol(uid).doc(notifId).update({'isRead': true});
  }

  Future<void> markAllAsRead(String uid) async {
    if (uid.isEmpty) return;
    final unread = await _notifCol(uid).where('isRead', isEqualTo: false).get();
    if (unread.docs.isEmpty) return;
    final batch = _firestore.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }

  Future<void> sendNotification({
    required String targetUid,
    required String actorUid,
    required NotificationType type,
    String? postId,
    String? postPreviewUrl,
    String? commentText,
  }) async {
    if (targetUid.isEmpty || actorUid.isEmpty || targetUid == actorUid) return;

    final actorDoc = await _firestore.collection('users').doc(actorUid).get();
    final actorData = actorDoc.data() ?? const <String, dynamic>{};
    final rawName = (actorData['displayName'] as String?)?.trim() ?? '';
    final actorName = rawName.isEmpty ? 'Setlog User' : rawName;
    final actorPhoto = (actorData['photoUrl'] as String?)?.trim();

    final docId = type == NotificationType.like && postId != null
        ? 'like_${actorUid}_$postId'
        : type == NotificationType.follow
            ? 'follow_$actorUid'
            : null;

    final ref = docId != null
        ? _notifCol(targetUid).doc(docId)
        : _notifCol(targetUid).doc();

    await ref.set({
      'type': type.name,
      'actorUid': actorUid,
      'actorName': actorName,
      if (actorPhoto != null && actorPhoto.isNotEmpty) 'actorPhoto': actorPhoto,
      if (postId != null) 'postId': postId,
      if (postPreviewUrl != null && postPreviewUrl.isNotEmpty)
        'postPreviewUrl': postPreviewUrl,
      if (commentText != null && commentText.trim().isNotEmpty)
        'commentText': commentText.trim(),
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Ilova yopiq paytda ham telefonga push yuborish
    final pushBody = _buildPushBody(
      actorName: actorName,
      type: type,
      commentText: commentText,
    );

    unawaited(
      _pushService.sendPushToUser(
        targetUid: targetUid,
        title: 'Setlog',
        body: pushBody,
        data: {
          'type': type.name,
          'actorUid': actorUid,
          if (postId != null && postId.isNotEmpty) 'postId': postId,
        },
      ),
    );
  }

  String _buildPushBody({
    required String actorName,
    required NotificationType type,
    String? commentText,
  }) {
    final comment = commentText?.trim() ?? '';
    switch (type.name) {
      case 'like':
        return '$actorName postingizga layk bosdi';
      case 'follow':
        return '$actorName sizga obuna bo‘ldi';
      case 'comment':
        return comment.isNotEmpty
            ? '$actorName izoh qoldirdi: $comment'
            : '$actorName postingizga izoh qoldirdi';
      default:
        return comment.isNotEmpty
            ? '$actorName: $comment'
            : '$actorName yangi bildirishnoma yubordi';
    }
  }
}