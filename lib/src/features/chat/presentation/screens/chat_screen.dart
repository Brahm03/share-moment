import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/presentation/bloc/chat_bloc.dart';
import 'package:share_moment/src/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:share_moment/src/features/chat/presentation/screens/new_chat_screen.dart';
import 'package:share_moment/src/features/chat/presentation/widgets/chat_widgets.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
import 'package:share_moment/widgets/zest_shimmer.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, this.refreshSignal});

  final Listenable? refreshSignal;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ChatBloc>(
      create: (ctx) =>
          ChatBloc(repository: ctx.read<ChatRepository>())
            ..add(const ChatStarted()),
      child: _ChatView(refreshSignal: refreshSignal),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView({this.refreshSignal});

  final Listenable? refreshSignal;

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final ScrollController _scroll = ScrollController();
  String? _selectedConversationId;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_onRefreshSignal);
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onRefreshSignal);
    _scroll.dispose();
    super.dispose();
  }

  void _onRefreshSignal() {
    if (!mounted) return;
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    context.read<ChatBloc>().add(const ChatStarted());
  }

  void _openNewChat() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NewChatScreen()),
    );
  }

  void _onTapConversation(
    BuildContext context,
    ChatConversation conversation,
    bool isSplitView,
  ) {
    Z.hapticTap();
    if (isSplitView) {
      setState(() => _selectedConversationId = conversation.id);
    } else {
      ChatRoomScreen.open(context, conversation);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    // Двухпанельный режим: планшет или двухэкранное устройство с петлёй.
    final isSplitView = ZLayout.isWide(context);

    return BlocBuilder<ChatBloc, ChatState>(
      builder: (context, state) {
        ChatConversation? activeConversation;
        if (_selectedConversationId != null) {
          for (final item in state.conversations) {
            if (item.id == _selectedConversationId) {
              activeConversation = item;
              break;
            }
          }
        }

        final listPane = _buildListPane(
          context: context,
          state: state,
          myUid: myUid,
          isSplitView: isSplitView,
          selectedId: activeConversation?.id,
        );

        // На телефоне — обычная push-навигация на экран переписки.
        if (!isSplitView) return listPane;

        // Мастер-детейл: слева список, справа открытая переписка.
        return ZTwoPane(
          tabletStartWidth: 360,
          startPane: listPane,
          endPane: activeConversation == null
              ? _SplitEmptyRoom(onNewChat: _openNewChat)
              : KeyedSubtree(
                  key: ValueKey(activeConversation.id),
                  child: ChatRoomScreen(
                    conversation: activeConversation,
                    embedded: true,
                  ),
                ),
        );
      },
    );
  }

  Widget _buildListPane({
    required BuildContext context,
    required ChatState state,
    required String myUid,
    required bool isSplitView,
    required String? selectedId,
  }) {
    return ZPage(
      controller: _scroll,
      children: [
        ZHeader(
          title: context.l10n.chatTitle,
          large: true,
          actions: [
            ZIconButton(icon: Icons.edit_outlined, onTap: _openNewChat),
          ],
        ),
        if (state.conversations.isEmpty) ...[
          if (state.status == ChatStatus.loading ||
              state.status == ChatStatus.initial)
            const ZCardListSkeleton(rows: 5)
          else if (state.status == ChatStatus.failure)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: ZBlock(
                radius: 22,
                padding: const EdgeInsets.all(16),
                onTap: () => context.read<ChatBloc>().add(const ChatStarted()),
                child: Row(
                  children: [
                    Icon(Icons.refresh_rounded, color: Z.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.errorMessage ?? context.l10n.couldNotLoadChats,
                        style: Z.text(13, w: FontWeight.w600, color: Z.ink2),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            _ChatEmptyState(onStart: _openNewChat),
        ] else
          Padding(
            padding: EdgeInsets.fromLTRB(
              Z.isVk ? 10 : 16,
              4,
              Z.isVk ? 10 : 16,
              16,
            ),
            child: ZBlock(
              radius: Z.isVk ? 18 : 28,
              lip: Z.isVk ? 0 : 4,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                children: [
                  for (int i = 0; i < state.conversations.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: EdgeInsets.only(
                          left: Z.isVk ? 74 : 14,
                          right: 14,
                        ),
                        child: const ZDash(),
                      ),
                    _ConversationTile(
                      conversation: state.conversations[i],
                      myUid: myUid,
                      selected:
                          isSplitView && selectedId == state.conversations[i].id,
                      onTap: () => _onTapConversation(
                        context,
                        state.conversations[i],
                        isSplitView,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SplitEmptyRoom extends StatelessWidget {
  const _SplitEmptyRoom({required this.onNewChat});

  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ZIconTile(icon: Icons.forum_outlined, size: 56),
            const SizedBox(height: 16),
            Text(context.l10n.selectChatTitle, style: Z.display(22)),
            const SizedBox(height: 6),
            Text(
              context.l10n.selectChatSubtitle,
              textAlign: TextAlign.center,
              style: Z.text(13, w: FontWeight.w600, color: Z.ink2, height: 1.4),
            ),
            const SizedBox(height: 18),
            ZButton(
              label: context.l10n.newMessageTitle,
              icon: Icons.edit_outlined,
              block: false,
              small: true,
              onTap: onNewChat,
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.myUid,
    required this.onTap,
    this.selected = false,
  });

  final ChatConversation conversation;
  final String myUid;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final other = conversation.otherThan(myUid);
    final hasUnread = conversation.unreadCount > 0;
    final isMineLast =
        conversation.lastMessage.isNotEmpty &&
        conversation.lastSenderUid == myUid;
    final isSeen = conversation.isLastMessageSeenByOther(myUid);

    final preview = conversation.lastMessage.isEmpty
        ? 'Say hello'
        : (isMineLast
              ? 'You: ${conversation.lastMessage}'
              : conversation.lastMessage);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? Z.primarySoft.withValues(alpha: 0.65) : null,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            ChatAvatar(
              photoUrl: other.photoUrl,
              size: 50,
              tone: other.uid.hashCode,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    other.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14.5, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (isMineLast) ...[
                        Icon(
                          isSeen
                              ? Icons.done_all_rounded
                              : Icons.done_rounded,
                          size: 14,
                          color: isSeen ? Z.primary : Z.ink3,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(
                            12.5,
                            w: hasUnread ? FontWeight.w700 : FontWeight.w600,
                            color: hasUnread ? Z.ink : Z.ink2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatChatTime(conversation.lastMessageAt),
                  style: Z.text(11, w: FontWeight.w700, color: Z.ink3),
                ),
                const SizedBox(height: 5),
                if (hasUnread)
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: Z.primary,
                      borderRadius: BorderRadius.circular(999),
                      border: Z.isVk
                          ? null
                          : Border.all(color: Z.outline, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      conversation.unreadCount > 99
                          ? '99+'
                          : '${conversation.unreadCount}',
                      style: Z.text(
                        10.5,
                        w: FontWeight.w800,
                        color: Z.onPrimary,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatEmptyState extends StatelessWidget {
  const _ChatEmptyState({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: ZBlock(
        radius: 28,
        padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ZIconTile(icon: Icons.forum_outlined, size: 52),
            const SizedBox(height: 16),
            Text('No chats yet', style: Z.display(24)),
            const SizedBox(height: 6),
            Text(
              'Start a conversation with someone. Your messages appear here in '
              'real time.',
              style: Z.text(13, w: FontWeight.w600, color: Z.ink2, height: 1.4),
            ),
            const SizedBox(height: 18),
            ZButton(
              label: 'New message',
              icon: Icons.edit_outlined,
              onTap: onStart,
            ),
          ],
        ),
      ),
    );
  }
}
