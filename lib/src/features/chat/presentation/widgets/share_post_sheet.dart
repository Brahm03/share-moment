import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/model/chat_message.dart';
import 'package:share_moment/src/features/chat/presentation/widgets/chat_widgets.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';
import 'package:share_plus/share_plus.dart';

/// Открывает шторку «Поделиться»: отправка момента в чат Setlog или во
/// внешние приложения (Telegram, WhatsApp, Instagram, копирование ссылки).
Future<void> showSharePostSheet(BuildContext context, MomentPost post) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: ZLayout.sheetConstraints(context),
    builder: (_) => _SharePostSheet(post: post),
  );
}

class _SharePostSheet extends StatefulWidget {
  const _SharePostSheet({required this.post});

  final MomentPost post;

  @override
  State<_SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends State<_SharePostSheet> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _note = TextEditingController();

  Timer? _debounce;
  String _myUid = '';
  bool _loading = true;
  bool _shareRegistered = false;

  List<ChatMember> _recentChats = const [];
  List<ChatMember> _suggested = const [];
  List<ChatMember> _searchResults = const [];

  final Set<String> _sendingUids = {};
  final Set<String> _sentUids = {};

  bool get _isSearching => _search.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _loadInitialTargets();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadInitialTargets() async {
    final chatRepo = context.read<ChatRepository>();
    final userService = context.read<UserFirestoreService>();

    try {
      final results = await Future.wait([
        _myUid.isEmpty
            ? Future.value(const <ChatConversation>[])
            : chatRepo.watchConversations(_myUid).first,
        userService.randomSuggestedUsers(excludeUids: {_myUid}, limit: 20),
      ]);

      final conversations = results[0] as List<ChatConversation>;
      final users = results[1] as List<UserModel>;

      final recent = <ChatMember>[];
      final seenUids = <String>{_myUid};
      for (final conv in conversations) {
        final other = conv.otherThan(_myUid);
        if (other.uid.isNotEmpty && seenUids.add(other.uid)) {
          recent.add(other);
        }
      }

      final suggested = <ChatMember>[];
      for (final u in users) {
        if (u.uid.isNotEmpty && seenUids.add(u.uid)) {
          suggested.add(
            ChatMember(
              uid: u.uid,
              displayName: u.displayName,
              handle: u.handle,
              photoUrl: u.photoUrl,
            ),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _recentChats = recent;
        _suggested = suggested;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final term = value.trim();
    if (term.isEmpty) {
      setState(() => _searchResults = const []);
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 260), () async {
      final lower = term.toLowerCase();
      final seen = <String>{_myUid};
      final combined = <ChatMember>[];

      for (final m in _recentChats) {
        if (m.displayName.toLowerCase().contains(lower) ||
            m.handle.toLowerCase().contains(lower)) {
          if (seen.add(m.uid)) combined.add(m);
        }
      }

      try {
        final users = await context.read<UserFirestoreService>().searchUsers(
          term,
        );
        for (final u in users) {
          if (u.uid.isNotEmpty && seen.add(u.uid)) {
            combined.add(
              ChatMember(
                uid: u.uid,
                displayName: u.displayName,
                handle: u.handle,
                photoUrl: u.photoUrl,
              ),
            );
          }
        }
      } catch (_) {}

      if (!mounted) return;
      setState(() => _searchResults = combined);
    });
  }

  Future<void> _sendToChat(ChatMember target) async {
    if (_myUid.isEmpty) {
      ZSnackBar.warning(context, 'Sign in to share in chat');
      return;
    }
    if (_sendingUids.contains(target.uid) || _sentUids.contains(target.uid)) {
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _sendingUids.add(target.uid));

    final me = currentChatMember(context);
    final shared = SharedMomentPost.fromMomentPost(widget.post);
    final note = _note.text.trim();

    try {
      await context.read<ChatRepository>().sendMessage(
        me: me,
        other: target,
        text: note,
        sharedPost: shared,
      );
      if (!mounted) return;
      setState(() {
        _sendingUids.remove(target.uid);
        _sentUids.add(target.uid);
      });
      unawaited(_registerShareOnce());
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendingUids.remove(target.uid));
      ZSnackBar.error(context, 'Could not share: $e');
    }
  }

  Future<void> _registerShareOnce() async {
    if (_shareRegistered || widget.post.id.isEmpty || widget.post.isPrivate) {
      return;
    }
    _shareRegistered = true;
    try {
      await context.read<MomentRepository>().registerShare(widget.post.id);
    } catch (_) {}
  }

  String _sharePayloadText() {
    final post = widget.post;
    final parts = <String>[
      if (post.description.trim().isNotEmpty) post.description.trim(),
      if (post.fileUrl.isNotEmpty) post.fileUrl,
    ];
    return parts.isEmpty ? 'Setlog Moment' : parts.join('\n\n');
  }

  Future<void> _shareToExternalApps() async {
    final text = _sharePayloadText();
    try {
      final result = await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Setlog Moment'),
      );
      if (result.status == ShareResultStatus.success) {
        unawaited(_registerShareOnce());
      }
    } catch (e) {
      if (mounted) ZSnackBar.error(context, 'Could not share: $e');
    }
  }

  Future<void> _copyLink() async {
    final value = widget.post.fileUrl.isNotEmpty
        ? widget.post.fileUrl
        : _sharePayloadText();
    await Clipboard.setData(ClipboardData(text: value));
    unawaited(_registerShareOnce());
    if (!mounted) return;
    Navigator.of(context).pop();
    ZSnackBar.success(context, 'Link copied');
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    final people = _isSearching
        ? _searchResults
        : <ChatMember>[..._recentChats, ..._suggested];

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: Z.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          border: Border(top: BorderSide(color: Z.outline, width: 2)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Z.line,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                child: Row(
                  children: [
                    Text('Share moment', style: Z.display(22)),
                    const Spacer(),
                    ZIconButton(
                      icon: Icons.close_rounded,
                      size: 36,
                      iconSize: 18,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              _PostMiniPreview(post: widget.post),
              ZSearch(
                hint: 'Search friends to send...',
                controller: _search,
                onChanged: _onSearchChanged,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: ZBlock(
                  radius: 18,
                  lip: 2,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: TextField(
                    controller: _note,
                    maxLines: 1,
                    style: Z.text(13.5, w: FontWeight.w600),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'Write a message (optional)...',
                      hintStyle: Z.text(
                        13.5,
                        w: FontWeight.w600,
                        color: Z.ink3,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ),
              Flexible(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        ),
                      )
                    : people.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'No people found',
                          style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                        itemCount: people.length,
                        itemBuilder: (context, index) {
                          final member = people[index];
                          return _ShareRecipientRow(
                            member: member,
                            sending: _sendingUids.contains(member.uid),
                            sent: _sentUids.contains(member.uid),
                            onSend: () => _sendToChat(member),
                          );
                        },
                      ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: ZDash(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: ZButton(
                        label: context.l10n.otherApps,
                        icon: Icons.ios_share_rounded,
                        tone: ZTone.primary,
                        small: true,
                        onTap: _shareToExternalApps,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ZButton(
                        label: context.l10n.copyLink,
                        icon: Icons.link_rounded,
                        tone: ZTone.plain,
                        small: true,
                        onTap: _copyLink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PostMiniPreview extends StatelessWidget {
  const _PostMiniPreview({required this.post});

  final MomentPost post;

  @override
  Widget build(BuildContext context) {
    final author = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : 'Setlog';
    final caption = post.description.trim().isNotEmpty
        ? post.description.trim()
        : 'Moment by $author';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: ZBlock(
        radius: 18,
        lip: 2,
        fill: Z.surface,
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 48,
                height: 48,
                child: post.fileUrl.isEmpty
                    ? ColoredBox(
                        color: Z.primarySoft,
                        child: Icon(
                          Icons.photo_outlined,
                          size: 20,
                          color: Z.onPrimarySoft,
                        ),
                      )
                    : CachedNetworkImage(
                        imageUrl: post.fileUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => const ShimmerBox(radius: 0),
                        errorWidget: (_, _, _) => ColoredBox(
                          color: Z.surface2,
                          child: Icon(
                            Icons.broken_image_outlined,
                            size: 18,
                            color: Z.ink3,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(12.5, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareRecipientRow extends StatelessWidget {
  const _ShareRecipientRow({
    required this.member,
    required this.sending,
    required this.sent,
    required this.onSend,
  });

  final ChatMember member;
  final bool sending;
  final bool sent;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ZBlock(
        radius: 20,
        lip: 2,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            ChatAvatar(
              photoUrl: member.photoUrl,
              size: 42,
              tone: member.uid.hashCode,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    member.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14, w: FontWeight.w800),
                  ),
                  Text(
                    member.handle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ZButton(
              label: sent ? context.l10n.sent : (sending ? '...' : context.l10n.send),
              icon: sent ? Icons.check_rounded : Icons.send_rounded,
              tone: sent ? ZTone.soft : ZTone.primary,
              small: true,
              block: false,
              onTap: (sending || sent) ? null : onSend,
            ),
          ],
        ),
      ),
    );
  }
}