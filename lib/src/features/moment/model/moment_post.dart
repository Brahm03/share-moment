import 'package:cloud_firestore/cloud_firestore.dart';

/// Один пост («момент»).
///
/// Сам файл хранится в Appwrite ([fileUrl] ведёт на него), а метаданные —
/// в Firebase Firestore сразу в двух местах с ОДНИМ И ТЕМ ЖЕ id:
/// - `overall` — общая лента в стиле Reels (все посты всех пользователей);
/// - `users/{uid}/moments` — личные моменты конкретного пользователя.
class MomentPost {
  const MomentPost({
    required this.id,
    required this.fileUrl,
    required this.description,
    required this.userId,
    this.authorName = '',
    this.uploadedTime,
    this.likesCount = 0,
    this.commentsCount = 0,
    this.sharesCount = 0,
  });

  final String id;
  final String fileUrl;
  final String description;
  final String userId;
  final String authorName;
  final DateTime? uploadedTime;

  /// Счётчики из `overall/{postId}`. Читаются безопасно: у старых постов
  /// этих полей нет, поэтому отсутствие трактуется как 0.
  final int likesCount;
  final int commentsCount;
  final int sharesCount;

  factory MomentPost.fromMap({
    required String id,
    required Map<String, dynamic> map,
  }) {
    return MomentPost(
      id: id,
      fileUrl: (map['file_url'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      userId: (map['user'] as String?) ?? '',
      authorName: (map['user_name'] as String?) ?? '',
      uploadedTime: _readTime(map['uploaded_time']),
      likesCount: (map['likesCount'] as num?)?.toInt() ?? 0,
      commentsCount: (map['commentsCount'] as num?)?.toInt() ?? 0,
      sharesCount: (map['sharesCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Данные для корневой коллекции `overall` (включает `user`).
  Map<String, dynamic> toMap() {
    return {
      'file_url': fileUrl,
      'description': description,
      'uploaded_time': uploadedTime == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(uploadedTime!),
      'user': userId,
      if (authorName.trim().isNotEmpty) 'user_name': authorName.trim(),
    };
  }

  /// Данные для подколлекции `users/{uid}/moments` (без поля `user`).
  Map<String, dynamic> toUserMap() {
    return {
      'file_url': fileUrl,
      'description': description,
      'uploaded_time': uploadedTime == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(uploadedTime!),
      if (authorName.trim().isNotEmpty) 'user_name': authorName.trim(),
    };
  }

  static DateTime? _readTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
