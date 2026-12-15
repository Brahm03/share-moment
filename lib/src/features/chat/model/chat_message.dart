import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';

/// Краткий снимок поста, отправленного в чат.
class SharedMomentPost {
  const SharedMomentPost({
    required this.postId,
    required this.fileUrl,
    this.fileId = '',
    this.description = '',
    this.authorUid = '',
    this.authorName = '',
  });

  final String postId;
  final String fileUrl;
  final String fileId;
  final String description;
  final String authorUid;
  final String authorName;

  factory SharedMomentPost.fromMomentPost(MomentPost post) => SharedMomentPost(
    postId: post.id,
    fileUrl: post.fileUrl,
    fileId: post.fileId,
    description: post.description.trim(),
    authorUid: post.userId,
    authorName: post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : 'Setlog',
  );

  MomentPost toMomentPost() => MomentPost(
    id: postId,
    fileUrl: fileUrl,
    fileId: fileId,
    description: description,
    userId: authorUid,
    authorName: authorName,
  );

  factory SharedMomentPost.fromMap(Map<String, dynamic> map) =>
      SharedMomentPost(
        postId: (map['postId'] as String?) ?? '',
        fileUrl: (map['fileUrl'] as String?) ?? '',
        fileId: (map['fileId'] as String?) ?? '',
        description: (map['description'] as String?) ?? '',
        authorUid: (map['authorUid'] as String?) ?? '',
        authorName: (map['authorName'] as String?) ?? 'Setlog',
      );

  Map<String, dynamic> toMap() => {
    'postId': postId,
    'fileUrl': fileUrl,
    'fileId': fileId,
    'description': description,
    'authorUid': authorUid,
    'authorName': authorName,
  };
}

/// Краткий снимок сообщения, на которое отвечает пользователь.
class ChatReply {
  const ChatReply({
    required this.messageId,
    required this.senderUid,
    required this.senderName,
    this.text = '',
    this.mediaType,
  });

  final String messageId;
  final String senderUid;
  final String senderName;
  final String text;

  /// `'image'`, `'gif'`, `'post'` или `null` для обычного текста.
  final String? mediaType;

  String get previewLabel {
    final trimmed = text.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (mediaType == 'post') return 'Shared moment';
    if (mediaType == 'gif') return 'GIF';
    if (mediaType == 'image') return 'Photo';
    return 'Message';
  }

  factory ChatReply.fromMap(Map<String, dynamic> map) => ChatReply(
    messageId: (map['messageId'] as String?) ?? '',
    senderUid: (map['senderUid'] as String?) ?? '',
    senderName: (map['senderName'] as String?) ?? 'Setlog User',
    text: (map['text'] as String?) ?? '',
    mediaType: map['mediaType'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'messageId': messageId,
    'senderUid': senderUid,
    'senderName': senderName,
    'text': text,
    if (mediaType != null) 'mediaType': mediaType,
  };
}

/// Одно сообщение в переписке.
///
/// Поддерживает текст, фото (`imageUrl`), GIF (`gifUrl`), пост (`sharedPost`)
/// и ответ (`replyTo`).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderUid,
    required this.text,
    this.imageUrl,
    this.imageFileId,
    this.gifUrl,
    this.sharedPost,
    this.replyTo,
    this.createdAt,
  });

  final String id;
  final String senderUid;
  final String text;
  final String? imageUrl;

  /// Идентификатор фото в ImageKit (нужен для удаления из хранилища).
  final String? imageFileId;

  final String? gifUrl;
  final SharedMomentPost? sharedPost;
  final ChatReply? replyTo;
  final DateTime? createdAt;

  bool get hasText => text.trim().isNotEmpty;
  bool get hasImage => (imageUrl ?? '').trim().isNotEmpty;
  bool get hasGif => (gifUrl ?? '').trim().isNotEmpty;
  bool get hasSharedPost => sharedPost != null && sharedPost!.postId.isNotEmpty;
  bool get hasMedia => hasImage || hasGif;

  /// Отправлено ли сообщение пользователем [uid].
  bool isMine(String uid) => senderUid == uid;

  /// Компактная подпись для превью в списке диалогов и в цитате ответа.
  String get previewLabel {
    final trimmed = text.trim();
    if (trimmed.isNotEmpty) {
      return hasSharedPost ? 'Moment: $trimmed' : trimmed;
    }
    if (hasSharedPost) return 'Shared a moment';
    if (hasGif) return 'GIF';
    if (hasImage) return 'Photo';
    return '';
  }

  /// Преобразует сообщение в [ChatReply] для ответа на него.
  ChatReply toReply({required String senderName}) => ChatReply(
    messageId: id,
    senderUid: senderUid,
    senderName: senderName,
    text: text.trim(),
    mediaType: hasSharedPost
        ? 'post'
        : (hasGif ? 'gif' : (hasImage ? 'image' : null)),
  );

  factory ChatMessage.fromDoc(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};

    final rawReply = data['replyTo'];
    final reply = rawReply is Map
        ? ChatReply.fromMap(Map<String, dynamic>.from(rawReply))
        : null;

    final rawPost = data['sharedPost'];
    final shared = rawPost is Map
        ? SharedMomentPost.fromMap(Map<String, dynamic>.from(rawPost))
        : null;

    return ChatMessage(
      id: doc.id,
      senderUid: (data['senderUid'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      imageUrl: _readNonEmpty(data['imageUrl']),
      imageFileId: _readNonEmpty(data['imageFileId']),
      gifUrl: _readNonEmpty(data['gifUrl']),
      sharedPost: shared != null && shared.postId.isNotEmpty ? shared : null,
      replyTo: reply,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  static String? _readNonEmpty(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }
}