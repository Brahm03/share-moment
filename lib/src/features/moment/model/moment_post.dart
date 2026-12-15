import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';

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
/// Сам файл хранится в ImageKit ([fileUrl] ведёт на него), а метаданные —
/// в Firebase Firestore:
/// - `public` пишется сразу в `overall` и `users/{uid}/moments` с одним id;
/// - `private` (только followers / following) пишется только в `users/{uid}/moments`.
class MomentPost {
  const MomentPost({
    required this.id,
    required this.fileUrl,
    required this.fileId,
    required this.description,
    required this.userId,
    this.authorName = '',
    this.uploadedTime,
    this.visibility = MomentVisibility.public,
    this.music,
    this.tags = const [],
    this.likesCount = 0,
    this.commentsCount = 0,
    this.sharesCount = 0,
    this.viewsCount = 0,
  });

  final String id;
  final String fileUrl;

  /// Идентификатор файла в ImageKit (нужен для удаления из хранилища).
  final String fileId;

  final String description;
  final String userId;
  final String authorName;
  final DateTime? uploadedTime;
  final MomentVisibility visibility;

  /// Необязательный трек, прикреплённый к посту.
  final MomentMusic? music;

  /// Хештеги без символа `#` (например, `travel`). Используются для поиска.
  final List<String> tags;

  bool get isPublic => visibility == MomentVisibility.public;
  bool get isPrivate => visibility == MomentVisibility.private;

  MomentPost copyWith({
    String? id,
    String? fileUrl,
    String? fileId,
    String? description,
    String? userId,
    String? authorName,
    DateTime? uploadedTime,
    MomentVisibility? visibility,
    MomentMusic? music,
    List<String>? tags,
  }) {
    return MomentPost(
      id: id ?? this.id,
      fileUrl: fileUrl ?? this.fileUrl,
      fileId: fileId ?? this.fileId,
      description: description ?? this.description,
      userId: userId ?? this.userId,
      authorName: authorName ?? this.authorName,
      uploadedTime: uploadedTime ?? this.uploadedTime,
      visibility: visibility ?? this.visibility,
      music: music ?? this.music,
      tags: tags ?? this.tags,
    );
  }

  /// Приводит введённый текст к «чистому» хештегу: убирает `#`, пробелы и
  /// служебные символы. Возвращает пустую строку, если тег невалиден.
  static String sanitizeTag(String raw) {
    var tag = raw.trim().replaceAll(RegExp(r'^#+'), '');
    return tag.replaceAll(RegExp(r'[^\p{L}\p{N}_]+', unicode: true), '');
  }

  /// Счётчики из `overall/{postId}`. Читаются безопасно: у старых постов
  /// этих полей нет, поэтому отсутствие трактуется как 0.
  final int likesCount;
  final int commentsCount;
  final int sharesCount;

  /// Число уникальных просмотров поста (см. `overall/{postId}/views/{uid}`).
  final int viewsCount;

  factory MomentPost.fromMap({
    required String id,
    required Map<String, dynamic> map,
    String? fallbackUserId,
  }) {
    return MomentPost(
      id: id,
      fileUrl: (map['file_url'] as String?) ?? '',
      fileId: (map['file_id'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      userId: (map['user'] as String?) ?? fallbackUserId ?? '',
      authorName: (map['user_name'] as String?) ?? '',
      uploadedTime: _readTime(map['uploaded_time']),
      visibility: MomentVisibility.fromValue(map['visibility']),
      music: _readMusic(map['music']),
      tags: _readTags(map['tags']),
      likesCount: (map['likesCount'] as num?)?.toInt() ?? 0,
      commentsCount: (map['commentsCount'] as num?)?.toInt() ?? 0,
      sharesCount: (map['sharesCount'] as num?)?.toInt() ?? 0,
      viewsCount: (map['viewsCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// Данные для корневой коллекции `overall` (только public, включает `user`).
  Map<String, dynamic> toMap() {
    return {
      'file_url': fileUrl,
      'file_id': fileId,
      'description': description,
      'uploaded_time': uploadedTime == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(uploadedTime!),
      'user': userId,
      'visibility': visibility.value,
      if (authorName.trim().isNotEmpty) 'user_name': authorName.trim(),
      if (music != null) 'music': music!.toJson(),
      if (tags.isNotEmpty) 'tags': tags,
    };
  }

  /// Данные для подколлекции `users/{uid}/moments` (без поля `user`).
  Map<String, dynamic> toUserMap() {
    return {
      'file_url': fileUrl,
      'file_id': fileId,
      'description': description,
      'uploaded_time': uploadedTime == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(uploadedTime!),
      'visibility': visibility.value,
      if (authorName.trim().isNotEmpty) 'user_name': authorName.trim(),
      if (music != null) 'music': music!.toJson(),
      if (tags.isNotEmpty) 'tags': tags,
    };
  }

  static List<String> _readTags(Object? value) {
    if (value is! List) return const [];
    final tags = <String>[];
    for (final item in value) {
      final tag = sanitizeTag(item?.toString() ?? '');
      if (tag.isNotEmpty && !tags.contains(tag)) tags.add(tag);
    }
    return tags;
  }

  static MomentMusic? _readMusic(Object? value) {
    if (value is! Map) return null;
    final music = MomentMusic.fromJson(Map<String, dynamic>.from(value));
    if (music.id.isEmpty && music.title.isEmpty) return null;
    return music;
  }

  static DateTime? _readTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
