import 'package:cloud_firestore/cloud_firestore.dart';

enum MomentVisibility {
  public,
  private;

  String get value => name;

  static MomentVisibility fromValue(Object? raw) {
    if (raw == 'private') return MomentVisibility.private;
    return MomentVisibility.public;
  }
}

/// Один пост («момент»).
///
/// Сам файл хранится в Appwrite ([fileUrl] ведёт на него), а метаданные —
/// в Firebase Firestore:
/// - `public` пишется сразу в `overall` и `users/{uid}/moments` с одним id;
/// - `private` (только followers / following) пишется только в `users/{uid}/moments`.
class MomentPost {
  const MomentPost({
    required this.id,
    required this.fileUrl,
    required this.description,
    required this.userId,
    this.authorName = '',
    this.uploadedTime,
    this.visibility = MomentVisibility.public,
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
  final MomentVisibility visibility;

  bool get isPublic => visibility == MomentVisibility.public;
  bool get isPrivate => visibility == MomentVisibility.private;

  MomentPost copyWith({
    String? id,
    String? fileUrl,
    String? description,
    String? userId,
    String? authorName,
    DateTime? uploadedTime,
    MomentVisibility? visibility,
  }) {
    return MomentPost(
      id: id ?? this.id,
      fileUrl: fileUrl ?? this.fileUrl,
      description: description ?? this.description,
      userId: userId ?? this.userId,
      authorName: authorName ?? this.authorName,
      uploadedTime: uploadedTime ?? this.uploadedTime,
      visibility: visibility ?? this.visibility,
    );
  }

  /// Счётчики из `overall/{postId}`. Читаются безопасно: у старых постов
  /// этих полей нет, поэтому отсутствие трактуется как 0.
  final int likesCount;
  final int commentsCount;
  final int sharesCount;

  factory MomentPost.fromMap({
    required String id,
    required Map<String, dynamic> map,
    String? fallbackUserId,
  }) {
    return MomentPost(
      id: id,
      fileUrl: (map['file_url'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      userId: (map['user'] as String?) ?? fallbackUserId ?? '',
      authorName: (map['user_name'] as String?) ?? '',
      uploadedTime: _readTime(map['uploaded_time']),
      visibility: MomentVisibility.fromValue(map['visibility']),
      likesCount: (map['likesCount'] as num?)?.toInt() ?? 0,
      commentsCount: (map['commentsCount'] as num?)?.toInt() ?? 0,
      sharesCount: (map['sharesCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Данные для корневой коллекции `overall` (только public, включает `user`).
  Map<String, dynamic> toMap() {
    return {
      'file_url': fileUrl,
      'description': description,
      'uploaded_time': uploadedTime == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(uploadedTime!),
      'user': userId,
      'visibility': visibility.value,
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
      'visibility': visibility.value,
      if (authorName.trim().isNotEmpty) 'user_name': authorName.trim(),
    };
  }

  static DateTime? _readTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}