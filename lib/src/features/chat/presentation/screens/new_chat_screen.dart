import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:share_moment/src/features/chat/presentation/widgets/chat_widgets.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Поиск человека, чтобы начать с ним личную переписку.
class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});

  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  final TextEditingController _query = TextEditingController();
  Timer? _debounce;
  late Future<List<UserModel>> _future;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _future = _loadSuggestions();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<List<UserModel>> _loadSuggestions() {
    final service = context.read<UserFirestoreService>();
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return service.randomSuggestedUsers(excludeUids: {myUid}, limit: 24);
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      final term = value.trim();
      final service = context.read<UserFirestoreService>();
      setState(() {
        _future = term.isEmpty ? _loadSuggestions() : service.searchUsers(term);
      });
    });
  }

  Future<void> _startChat(UserModel user) async {
    if (_opening || user.uid.isEmpty) return;
    setState(() => _opening = true);

    final me = currentChatMember(context);
    final other = ChatMember(
      uid: user.uid,
      displayName: user.displayName,
      handle: user.handle,
      photoUrl: user.photoUrl,
    );

    try {
      final id = await context.read<ChatRepository>().ensureConversation(
        me: me,
        other: other,
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(
            conversation: ChatConversation(id: id, members: [me, other]),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _opening = false);
      ZSnackBar.error(context, 'Could not open chat: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.canvas,
      // В скине VK системная зона сверху не резервируется — ZHeader сам
      // добавляет отступ под статус-бар.
      body: ZSafeArea(
        child: Column(
          children: [
            const ZHeader(title: 'New message', showBack: true),
            ZSearch(
              hint: 'Search people',
              controller: _query,
              onChanged: _onQueryChanged,
            ),
            Expanded(
              child: FutureBuilder<List<UserModel>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2.6),
                      ),
                    );
                  }

                  final users = snapshot.data ?? const <UserModel>[];
                  if (users.isEmpty) {
                    return Center(
                      child: Text(
                        'No people found',
                        style: Z.text(14, w: FontWeight.w700, color: Z.ink2),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: users.length,
                    itemBuilder: (context, index) => _UserTile(
                      user: users[index],
                      onTap: () => _startChat(users[index]),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.onTap});

  final UserModel user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ZBlock(
        radius: 22,
        lip: 3,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: onTap,
        child: Row(
          children: [
            ChatAvatar(
              photoUrl: user.photoUrl,
              size: 46,
              tone: user.uid.hashCode,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14.5, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                  ),
                ],
              ),
            ),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}
