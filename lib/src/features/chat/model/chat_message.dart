import 'package:cloud_firestore/cloud_firestore.dart';

/// Одно сообщение в переписке.
///
/// Хранится в `conversations/{conversationId}/messages/{messageId}`. Само
/// сообщение знает только отправителя и текст — принадлежность диалогу задаёт
/// путь документа.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderUid,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String senderUid;
  final String text;
  final DateTime? createdAt;

  /// Отправлено ли сообщение пользователем [uid].
  bool isMine(String uid) => senderUid == uid;

  factory ChatMessage.fromDoc(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
    return ChatMessage(
      id: doc.id,
      senderUid: (data['senderUid'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
