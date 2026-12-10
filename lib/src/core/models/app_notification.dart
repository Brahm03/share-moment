import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationType { like, comment, follow, share, system, security }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.actorUid,
    required this.actorName,
    this.actorPhoto,
    this.postId,
    this.postPreviewUrl,
    this.commentText,
    this.isRead = false,
    this.createdAt,
  });

  final String id;
  final NotificationType type;
  final String actorUid;
  final String actorName;
  final String? actorPhoto;
  final String? postId;
  final String? postPreviewUrl;
  final String? commentText;
  final bool isRead;
  final DateTime? createdAt;

  String get message {
    switch (type) {
      case NotificationType.like:
        return 'Liked your moment';
      case NotificationType.comment:
        final text = (commentText ?? '').trim();
        return text.isEmpty ? 'Commented on your moment' : 'Commented: $text';
      case NotificationType.follow:
        return 'Started following you';
      case NotificationType.share:
        return 'Shared your moment';
      case NotificationType.security:
        return commentText ?? 'New login recognized on your account';
      case NotificationType.system:
        return commentText ?? 'New update from Setlog';
    }
  }

  String get tag {
    switch (type) {
      case NotificationType.like:
        return 'Like';
      case NotificationType.comment:
        return 'Comment';
      case NotificationType.follow:
        return 'Follow';
      case NotificationType.share:
        return 'Share';
      case NotificationType.security:
        return 'Security';
      case NotificationType.system:
        return 'Setlog';
    }
  }

  factory AppNotification.fromDoc(DocumentSnapshot doc) {
    final raw = doc.data();
    final data =
        raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
    final rawType = (data['type'] as String? ?? 'system').toLowerCase();
    final type = NotificationType.values.firstWhere(
      (e) => e.name == rawType,
      orElse: () => NotificationType.system,
    );
    final ts = data['createdAt'];
    final rawName = (data['actorName'] as String?)?.trim() ?? '';

    return AppNotification(
      id: doc.id,
      type: type,
      actorUid: data['actorUid'] as String? ?? '',
      actorName: rawName.isNotEmpty ? rawName : 'Setlog User',
      actorPhoto: data['actorPhoto'] as String?,
      postId: data['postId'] as String?,
      postPreviewUrl: data['postPreviewUrl'] as String?,
      commentText: data['commentText'] as String?,
      isRead: data['isRead'] as bool? ?? false,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}