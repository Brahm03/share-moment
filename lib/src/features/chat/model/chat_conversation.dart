import 'package:cloud_firestore/cloud_firestore.dart';

/// Снимок публичного профиля участника переписки. Хранится прямо в документе
/// диалога, чтобы список чатов рисовался без дополнительных чтений.
class ChatMember {
  const ChatMember({
    required this.uid,
    required this.displayName,
    required this.handle,
    this.photoUrl,
  });

  final String uid;
  final String displayName;
  final String handle;
  final String? photoUrl;

  factory ChatMember.fromMap(Map<String, dynamic> map) => ChatMember(
    uid: (map['uid'] as String?) ?? '',
    displayName: (map['displayName'] as String?) ?? 'Setlog User',
    handle: (map['handle'] as String?) ?? '@setlog',
    photoUrl: map['photoUrl'] as String?,
  );

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'displayName': displayName,
    'handle': handle,
    'photoUrl': photoUrl,
  };
}

/// Диалог 1:1.
///
/// [id] — отсортированные uid участников, соединённые `_`, поэтому у обоих
/// собеседников это один и тот же документ `conversations/{id}`.
class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.members,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastSenderUid = '',
    this.unreadCount = 0,
    this.otherUnreadCount = 0,
  });

  final String id;
  final List<ChatMember> members;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String lastSenderUid;

  /// Число непрочитанных сообщений для текущего пользователя.
  final int unreadCount;

  /// Число непрочитанных сообщений у собеседника (0 → последнее наше сообщение прочитано).
  final int otherUnreadCount;

  /// Прочитано ли последнее сообщение собеседником.
  bool isLastMessageSeenByOther(String currentUid) =>
      lastMessage.isNotEmpty &&
      lastSenderUid == currentUid &&
      otherUnreadCount == 0;

  /// Собеседник относительно [currentUid].
  ChatMember otherThan(String currentUid) {
    for (final member in members) {
      if (member.uid != currentUid) return member;
    }
    return members.isEmpty
        ? const ChatMember(uid: '', displayName: 'Setlog User', handle: '@setlog')
        : members.first;
  }

  factory ChatConversation.fromDoc(DocumentSnapshot doc, String currentUid) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};

    final members = <ChatMember>[];
    final rawMembers = data['members'];
    if (rawMembers is List) {
      for (final item in rawMembers) {
        if (item is Map<String, dynamic>) {
          members.add(ChatMember.fromMap(item));
        }
      }
    }

    int myUnread = 0;
    int otherUnread = 0;
    final unreadMap = data['unreadCounts'];
    if (unreadMap is Map) {
      final rawMine = unreadMap[currentUid];
      if (rawMine is num) myUnread = rawMine.toInt();

      for (final entry in unreadMap.entries) {
        if (entry.key != currentUid && entry.value is num) {
          otherUnread = (entry.value as num).toInt();
          break;
        }
      }
    }

    return ChatConversation(
      id: doc.id,
      members: members,
      lastMessage: (data['lastMessage'] as String?) ?? '',
      lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
      lastSenderUid: (data['lastSenderUid'] as String?) ?? '',
      unreadCount: myUnread,
      otherUnreadCount: otherUnread,
    );
  }
}