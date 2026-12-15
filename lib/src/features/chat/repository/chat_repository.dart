import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/core/service/cloudflare_push_service.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/model/chat_message.dart';

abstract interface class ChatRepository {
  Stream<List<ChatConversation>> watchConversations(String uid);

  Stream<ChatConversation?> watchConversation(
    String conversationId,
    String currentUid,
  );

  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    int limit = 50,
  });

  Future<String> ensureConversation({
    required ChatMember me,
    required ChatMember other,
  });

  Future<void> sendMessage({
    required ChatMember me,
    required ChatMember other,
    String text = '',
    String? imageUrl,
    String? imageFileId,
    String? gifUrl,
    SharedMomentPost? sharedPost,
    ChatReply? replyTo,
  });

  Future<void> deleteMessage({
    required String conversationId,
    required String messageId,
  });

  Future<void> markRead({required String conversationId, required String uid});

  static String idFor(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('_');
  }
}

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    FirebaseFirestore? firestore,
    CloudflarePushService? pushService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _pushService = pushService ??
            CloudflarePushService(
              firestore: firestore ?? FirebaseFirestore.instance,
            );

  static const String _conversations = 'conversations';
  static const String _messages = 'messages';

  final FirebaseFirestore _firestore;
  final CloudflarePushService _pushService;

  CollectionReference get _root => _firestore.collection(_conversations);

  @override
  Stream<List<ChatConversation>> watchConversations(String uid) {
    if (uid.isEmpty) return Stream.value(const <ChatConversation>[]);

    return _root.where('participants', arrayContains: uid).snapshots().map((
      snapshot,
    ) {
      final items = snapshot.docs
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
  Stream<ChatConversation?> watchConversation(
    String conversationId,
    String currentUid,
  ) {
    if (conversationId.isEmpty || currentUid.isEmpty) {
      return Stream.value(null);
    }

    return _root.doc(conversationId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return ChatConversation.fromDoc(doc, currentUid);
    });
  }

  @override
  Stream<List<ChatMessage>> watchMessages(
    String conversationId, {
    int limit = 50,
  }) {
    if (conversationId.isEmpty) return Stream.value(const <ChatMessage>[]);

    return _root
        .doc(conversationId)
        .collection(_messages)
        .orderBy('createdAt', descending: true)
        .limit(limit)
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
      final sortedMembers = _sortedMembers(me, other);
      await ref.set({
        'participants': sortedMembers.map((m) => m.uid).toList(),
        'members': sortedMembers.map((m) => m.toMap()).toList(),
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
    String text = '',
    String? imageUrl,
    String? imageFileId,
    String? gifUrl,
    SharedMomentPost? sharedPost,
    ChatReply? replyTo,
  }) async {
    final trimmed = text.trim();
    final image = (imageUrl ?? '').trim();
    final imageId = (imageFileId ?? '').trim();
    final gif = (gifUrl ?? '').trim();
    final hasPost = sharedPost != null && sharedPost.postId.isNotEmpty;

    if ((trimmed.isEmpty && image.isEmpty && gif.isEmpty && !hasPost) ||
        me.uid.isEmpty ||
        other.uid.isEmpty ||
        me.uid == other.uid) {
      return;
    }

    final id = ChatRepository.idFor(me.uid, other.uid);
    final ref = _root.doc(id);
    final sortedMembers = _sortedMembers(me, other);

    final preview = trimmed.isNotEmpty
        ? (hasPost ? 'Moment: $trimmed' : trimmed)
        : (hasPost
            ? 'Shared a moment'
            : (gif.isNotEmpty ? 'GIF' : 'Photo'));

    final batch = _firestore.batch();
    batch.set(ref.collection(_messages).doc(), {
      'senderUid': me.uid,
      'text': trimmed,
      if (image.isNotEmpty) 'imageUrl': image,
      if (image.isNotEmpty && imageId.isNotEmpty) 'imageFileId': imageId,
      if (gif.isNotEmpty) 'gifUrl': gif,
      if (hasPost) 'sharedPost': sharedPost.toMap(),
      if (replyTo != null) 'replyTo': replyTo.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(ref, {
      'participants': sortedMembers.map((m) => m.uid).toList(),
      'members': sortedMembers.map((m) => m.toMap()).toList(),
      'lastMessage': preview,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderUid': me.uid,
      'unreadCounts': {
        me.uid: 0,
        other.uid: FieldValue.increment(1),
      },
    }, SetOptions(merge: true));

    await batch.commit();

    // Yuboruvchi ismini xavfsiz olish va push jo'natish
    final meMap = me.toMap();
    final senderName =
        (meMap['displayName'] ?? meMap['name'] ?? 'Yangi xabar')
            .toString()
            .trim();

    unawaited(
      _pushService.sendPushToUser(
        targetUid: other.uid,
        title: senderName.isEmpty ? 'Yangi xabar' : senderName,
        body: preview,
        data: {
          'type': 'chat',
          'conversationId': id,
          'senderUid': me.uid,
        },
      ),
    );
  }

  @override
  Future<void> deleteMessage({
    required String conversationId,
    required String messageId,
  }) async {
    if (conversationId.isEmpty || messageId.isEmpty) return;

    final convRef = _root.doc(conversationId);
    await convRef.collection(_messages).doc(messageId).delete();

    final latestSnap = await convRef
        .collection(_messages)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .get();

    if (latestSnap.docs.isEmpty) {
      await convRef.update({
        'lastMessage': '',
        'lastSenderUid': '',
      });
    } else {
      final latest = ChatMessage.fromDoc(latestSnap.docs.first);
      await convRef.update({
        'lastMessage': latest.previewLabel,
        'lastMessageAt': latest.createdAt != null
            ? Timestamp.fromDate(latest.createdAt!)
            : FieldValue.serverTimestamp(),
        'lastSenderUid': latest.senderUid,
      });
    }
  }

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
  }) async {
    if (conversationId.isEmpty || uid.isEmpty) return;
    try {
      await _root.doc(conversationId).update({'unreadCounts.$uid': 0});
    } on FirebaseException catch (e) {
      if (e.code != 'not-found') rethrow;
    }
  }

  List<ChatMember> _sortedMembers(ChatMember a, ChatMember b) {
    final list = [a, b]..sort((x, y) => x.uid.compareTo(y.uid));
    return list;
  }
}