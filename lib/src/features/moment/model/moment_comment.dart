import 'package:cloud_firestore/cloud_firestore.dart';

/// Один комментарий к посту: `overall/{postId}/comments/{commentId}`.
class MomentComment {
  const MomentComment({
    required this.id,
    required this.text,
    required this.userId,
    required this.userName,
    required this.userPhoto,
    this.parentId,
    this.gifUrl,
    this.imageUrl,
    this.createdAt,
    this.likesCount = 0,
  });

  final String id;

  /// Текстовое содержимое (может быть пустым, если есть GIF/фото).
  final String text;

  /// uid автора комментария (поле `user`).
  final String userId;

  /// Имя автора (поле `user_name`).
  final String userName;

  /// Ссылка на аватар автора (поле `user_photo`), может быть пустой.
  final String userPhoto;

  /// id родительского комментария (поле `parent_id`). `null` для корневого.
  final String? parentId;

  /// Ссылка на GIF из KLIPY (поле `gif_url`).
  final String? gifUrl;

  /// Ссылка на фото в Appwrite Storage (поле `image_url`).
  final String? imageUrl;

  final DateTime? createdAt;

  /// Число лайков комментария (`overall/{postId}/comments/{id}.likesCount`).
  final int likesCount;

  /// Есть ли у комментария хоть какое-то содержимое для показа.
  bool get hasText => text.trim().isNotEmpty;
  bool get hasGif => (gifUrl ?? '').trim().isNotEmpty;
  bool get hasImage => (imageUrl ?? '').trim().isNotEmpty;

  factory MomentComment.fromMap({
    required String id,
    required Map<String, dynamic> map,
  }) {
    return MomentComment(
      id: id,
      text: (map['text'] as String?) ?? '',
      userId: (map['user'] as String?) ?? '',
      userName: (map['user_name'] as String?) ?? '',
      userPhoto: (map['user_photo'] as String?) ?? '',
      parentId: _readString(map['parent_id']),
      gifUrl: _readString(map['gif_url']),
      imageUrl: _readString(map['image_url']),
      createdAt: _readTime(map['createdAt']),
      likesCount: (map['likesCount'] as num?)?.toInt() ?? 0,
    );
  }

  static String? _readString(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static DateTime? _readTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
