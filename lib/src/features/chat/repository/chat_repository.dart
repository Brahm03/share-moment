import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/model/chat_message.dart';

/// Доступ к перепискам и сообщениям в Firestore.
///
/// Схема:
/// * `conversations/{conversationId}` — карточка диалога с участниками,
///   последним сообщением и счётчиками непрочитанного для каждого участника;
/// * `conversations/{conversationId}/messages/{messageId}` — сами сообщения.
///
/// `conversationId` строится из отсортированных uid, поэтому оба участника
/// пишут в один документ без «двух половинок» диалога.
abstract interface class ChatRepository {
  Stream<List<ChatConversation>> watchConversations(String uid);

  Stream<List<ChatMessage>> watchMessages(String conversationId);

  /// Создаёт диалог, если его ещё нет, и возвращает его id.
  Future<String> ensureConversation({
    required ChatMember me,
    required ChatMember other,
  });

  Future<void> sendMessage({
    required ChatMember me,
    required ChatMember other,
    required String text,
  });

  /// Сбрасывает счётчик непрочитанного для [uid].
  Future<void> markRead({required String conversationId, required String uid});

  static String idFor(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('_');
  }
}

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String _conversations = 'conversations';
  static const String _messages = 'messages';

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _root =>
      _firestore.collection(_conversations);

  @override
  Stream<List<ChatConversation>> watchConversations(String uid) {
    if (uid.isEmpty) return Stream.value(const <ChatConversation>[]);

    return _root.where('participants', arrayContains: uid).snapshots().map((
      snapshot,
    ) {
      final items =
          snapshot.docs
              .map((doc) => ChatConversation.fromDoc(doc, uid))
              .toList()
            ..sort((a, b) {
              final first = a.lastMessageAt;
              final second = b.lastMessageAt;
              if (first == null && second == null) return 0;
              if (first == null) return 1;
              if (second == null) return -1;
              return second.compareTo(first);
            });
      return items;
    });
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String conversationId) {
    if (conversationId.isEmpty) return Stream.value(const <ChatMessage>[]);

    return _root
        .doc(conversationId)
        .collection(_messages)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(ChatMessage.fromDoc).toList());
  }

  @override
  Future<String> ensureConversation({
    required ChatMember me,
    required ChatMember other,
  }) async {
    final id = ChatRepository.idFor(me.uid, other.uid);
    final ref = _root.doc(id);
    final snapshot = await ref.get();
    if (!snapshot.exists) {
      await ref.set({
        'participants': [me.uid, other.uid],
        'members': [me.toMap(), other.toMap()],
        'lastMessage': '',
        'lastMessageAt': FieldValue.serverTimestamp(),
        'lastSenderUid': '',
        'unreadCounts': {me.uid: 0, other.uid: 0},
      });
    }
    return id;
  }

  @override
  Future<void> sendMessage({
    required ChatMember me,
    required ChatMember other,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || me.uid.isEmpty || other.uid.isEmpty) return;

    final id = await ensureConversation(me: me, other: other);
    final ref = _root.doc(id);

    final batch = _firestore.batch();
    batch.set(ref.collection(_messages).doc(), {
      'senderUid': me.uid,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(ref, {
      'participants': [me.uid, other.uid],
      'members': [me.toMap(), other.toMap()],
      'lastMessage': trimmed,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderUid': me.uid,
      'unreadCounts.${other.uid}': FieldValue.increment(1),
    }, SetOptions(merge: true));
    await batch.commit();
  }

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
  }) async {
    if (conversationId.isEmpty || uid.isEmpty) return;
    await _root.doc(conversationId).set({
      'unreadCounts.$uid': 0,
    }, SetOptions(merge: true));
  }
}
