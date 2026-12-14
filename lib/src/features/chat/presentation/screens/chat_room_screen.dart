import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/model/chat_message.dart';
import 'package:share_moment/src/features/chat/presentation/widgets/chat_widgets.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Экран переписки 1:1: живой поток сообщений и поле ввода внизу.
class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({super.key, required this.conversation});

  final ChatConversation conversation;

  static Future<void> open(
    BuildContext context,
    ChatConversation conversation,
  ) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(conversation: conversation),
      ),
    );
  }

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _input = TextEditingController();
  final List<ChatMessage> _messages = [];

  StreamSubscription<List<ChatMessage>>? _subscription;
  String _myUid = '';

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final repository = context.read<ChatRepository>();

    _subscription = repository.watchMessages(widget.conversation.id).listen((
      items,
    ) {
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(items);
      });
      if (items.isNotEmpty && items.last.senderUid != _myUid) {
        repository.markRead(
          conversationId: widget.conversation.id,
          uid: _myUid,
        );
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      repository.markRead(conversationId: widget.conversation.id, uid: _myUid);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;

    final me = currentChatMember(context);
    final other = widget.conversation.otherThan(me.uid);
    _input.clear();

    try {
      await context.read<ChatRepository>().sendMessage(
        me: me,
        other: other,
        text: text,
      );
    } catch (e) {
      if (mounted) ZSnackBar.error(context, 'Could not send: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final other = widget.conversation.otherThan(_myUid);

    return Scaffold(
      backgroundColor: Z.canvas,
      // В скине VK верхняя системная зона не резервируется: контент идёт под
      // статус-бар, а ZHeader сам добавляет отступ под него.
      body: ZSafeArea(
        child: Column(
          children: [
            ZHeader(
              showBack: true,
              titleWidget: Row(
                children: [
                  ChatAvatar(
                    photoUrl: other.photoUrl,
                    size: 34,
                    tone: other.uid.hashCode,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      other.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.display(20),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _messages.isEmpty
                  ? _RoomEmptyState(name: other.displayName)
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[_messages.length - 1 - index];
                        return _MessageBubble(
                          message: message,
                          isMine: message.senderUid == _myUid,
                          photoUrl: other.photoUrl,
                          tone: other.uid.hashCode,
                        );
                      },
                    ),
            ),
            _Composer(controller: _input, onSend: _send),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.photoUrl,
    required this.tone,
  });

  final ChatMessage message;
  final bool isMine;
  final String? photoUrl;
  final int tone;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.skin == AppSkin.vk;

    final Widget bubble = vk
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: isMine
                  ? (Z.isDark ? Z.primary : const Color(0xFFCCE4FF))
                  : Z.surface,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isMine ? 16 : 5),
                bottomRight: Radius.circular(isMine ? 5 : 16),
              ),
              border: Border.all(color: Z.cardBorder, width: 0.6),
              boxShadow: [
                BoxShadow(
                  color: Z.glassShadow,
                  blurRadius: 6,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.text,
                  style: Z.text(
                    14.5,
                    w: FontWeight.w500,
                    color: isMine && Z.isDark ? Z.onPrimary : Z.ink,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formatMessageTime(message.createdAt),
                  style: Z.text(
                    10.5,
                    w: FontWeight.w600,
                    color: isMine && Z.isDark
                        ? Z.onPrimary.withValues(alpha: 0.75)
                        : Z.ink3,
                  ),
                ),
              ],
            ),
          )
        : ZBlock(
            radius: 20,
            lip: 3,
            border: 2,
            fill: isMine ? Z.primary : Z.surface,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.text,
                  style: Z.text(
                    14.5,
                    w: FontWeight.w600,
                    color: isMine ? Z.onPrimary : Z.ink,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatMessageTime(message.createdAt),
                  style: Z.text(
                    10.5,
                    w: FontWeight.w700,
                    color: isMine
                        ? Z.onPrimary.withValues(alpha: 0.75)
                        : Z.ink3,
                  ),
                ),
              ],
            ),
          );

    final constrained = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.74,
      ),
      child: bubble,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            ChatAvatar(photoUrl: photoUrl, size: 30, tone: tone),
            const SizedBox(width: 8),
          ],
          constrained,
        ],
      ),
    );
  }
}

class _RoomEmptyState extends StatelessWidget {
  const _RoomEmptyState({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ZIconTile(icon: Icons.waving_hand_outlined, size: 48),
            const SizedBox(height: 14),
            Text(
              'Say hi to $name',
              textAlign: TextAlign.center,
              style: Z.text(14, w: FontWeight.w700, color: Z.ink2),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.onSend});

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: ZBlock(
                radius: Z.radiusField,
                lip: Z.isVk ? 0 : 3,
                fill: Z.isVk ? Z.surface2 : null,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  style: Z.text(14.5, w: FontWeight.w600),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Message',
                    hintStyle: Z.text(14.5, w: FontWeight.w600, color: Z.ink3),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ZIconButton(
              icon: Icons.arrow_upward_rounded,
              tone: ZTone.primary,
              size: 48,
              iconSize: 22,
              onTap: onSend,
            ),
          ],
        ),
      ),
    );
  }
}
