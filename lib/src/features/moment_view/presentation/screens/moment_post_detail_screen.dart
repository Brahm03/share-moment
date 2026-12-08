import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/comment_composer.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/comment_thread.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/post_actions_bar.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/widgets/shimmer_box.dart';

import '../../../../../widgets/zest_widgets.dart';

/// Детальный экран поста: медиа, действия (лайк/комменты/поделиться) и
/// дерево комментариев с ветками (без модальных шторок).
class MomentPostDetailScreen extends StatefulWidget {
  const MomentPostDetailScreen({super.key, required this.post});

  final MomentPost post;

  @override
  State<MomentPostDetailScreen> createState() => _MomentPostDetailScreenState();
}

class _MomentPostDetailScreenState extends State<MomentPostDetailScreen> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _composerController = TextEditingController();
  final FocusNode _composerFocus = FocusNode();
  final GlobalKey _commentsKey = GlobalKey();

  late final Stream<List<MomentComment>> _comments = context
      .read<MomentRepository>()
      .commentsStream(widget.post.id);

  StreamSubscription<List<MomentComment>>? _commentsSub;

  /// Комментарии, отправленные только что: показываем их сразу, а когда
  /// тот же документ придёт из Firestore — убираем локальную копию.
  final List<MomentComment> _optimistic = <MomentComment>[];

  MomentComment? _replyTo;

  @override
  void initState() {
    super.initState();
    _commentsSub = _comments.listen(_pruneOptimistic);
  }

  void _pruneOptimistic(List<MomentComment> streamed) {
    if (_optimistic.isEmpty || !mounted) return;
    final ids = streamed.map((c) => c.id).toSet();
    if (!_optimistic.any((c) => ids.contains(c.id))) return;
    setState(() => _optimistic.removeWhere((c) => ids.contains(c.id)));
  }

  @override
  void dispose() {
    _commentsSub?.cancel();
    _scroll.dispose();
    _composerController.dispose();
    _composerFocus.dispose();
    super.dispose();
  }

  void _startReply(MomentComment comment) {
    final name = comment.userName.trim().isNotEmpty
        ? comment.userName.trim()
        : 'user';
    final mention = '@$name';
    final current = _composerController.text;
    final body = current.startsWith('@')
        ? current.replaceFirst(RegExp(r'^@[^\s]*\s*'), '')
        : current;
    final next = '$mention $body';
    setState(() => _replyTo = comment);
    _composerController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToComments();
      _composerFocus.requestFocus();
    });
  }

  void _scrollToComments() {
    final ctx = _commentsKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      alignment: 0.05,
    );
  }

  Future<void> _confirmDelete(MomentComment comment) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Z.ink, width: 2),
        ),
        title: Text(
          'Удалить комментарий?',
          style: Z.text(16, w: FontWeight.w800),
        ),
        content: Text(
          'Вместе с ним удалятся все ответы в этой ветке.',
          style: Z.text(13, color: Z.ink2, height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Отмена',
              style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Удалить',
              style: Z.text(13.5, w: FontWeight.w800, color: Z.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<MomentRepository>().deleteComment(
        postId: widget.post.id,
        commentId: comment.id,
        uid: uid,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Не удалось удалить: $e'),
            backgroundColor: Z.danger,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final author = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : post.userId.isNotEmpty
        ? post.userId
        : 'Автор';

    return Scaffold(
      backgroundColor: Z.bg,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const ZHeader(title: 'Moment', showBack: true),
            Expanded(
              child: ListView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _buildPostCard(context, post, author),
                  const SizedBox(height: 18),
                  _buildComments(context, uid),
                ],
              ),
            ),
            _buildComposer(uid),
          ],
        ),
      ),
    );
  }

  Widget _buildPostCard(BuildContext context, MomentPost post, String author) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: ZBlock(
        radius: 26,
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LikeablePostMedia(
              postId: post.id,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 4 / 5,
                  child: post.fileUrl.isEmpty
                      ? const _ImageUnavailable()
                      : CachedNetworkImage(
                          imageUrl: post.fileUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const ShimmerBox(radius: 0),
                          errorWidget: (_, error, _) {
                            debugPrint(
                              'Moment image failed: post=${post.id}, '
                              'url=${post.fileUrl}, error=$error',
                            );
                            return const _ImageUnavailable();
                          },
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const ZAvatar(size: 44, tone: 1),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Z.display(19),
                            ),
                            if (post.uploadedTime != null)
                              Text(
                                DateFormat('dd.MM.yyyy HH:mm')
                                    .format(post.uploadedTime!.toLocal()),
                                style: Z.text(
                                  12,
                                  w: FontWeight.w600,
                                  color: Z.ink3,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const ZIconButton(
                        icon: Icons.more_horiz,
                        size: 36,
                        iconSize: 19,
                      ),
                    ],
                  ),
                  if (post.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      post.description.trim(),
                      style: Z.text(15, w: FontWeight.w600, height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(height: 1, color: Z.line2),
                  const SizedBox(height: 12),
                  PostActionsBar(post: post, onCommentsTap: _scrollToComments),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComments(BuildContext context, String? uid) {
    return Padding(
      key: _commentsKey,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: StreamBuilder<List<MomentComment>>(
        stream: _comments,
        builder: (context, snapshot) {
          final streamed = snapshot.data ?? const <MomentComment>[];
          // Только что отправленные комментарии показываем сразу, пока их нет
          // в потоке Firestore.
          final streamedIds = streamed.map((c) => c.id).toSet();
          final comments = <MomentComment>[
            ...streamed,
            ..._optimistic.where((c) => !streamedIds.contains(c.id)),
          ];
          final loading =
              snapshot.connectionState == ConnectionState.waiting &&
              comments.isEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Z.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.forum_outlined,
                      size: 21,
                      color: Z.onPrimarySoft,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Комментарии',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Z.display(20),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                    scale: animation,
                                    child: FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                  ),
                              child: ZBadge(
                                '${comments.length}',
                                key: ValueKey(comments.length),
                                fill: Z.primarySoft,
                                color: Z.onPrimarySoft,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Ответы собраны в ветки — читать беседу проще.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(
                            11.5,
                            w: FontWeight.w500,
                            color: Z.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.035),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: snapshot.hasError
                    ? const _CommentsError(key: ValueKey('comments-error'))
                    : loading
                    ? const Padding(
                        key: ValueKey('comments-loading'),
                        padding: EdgeInsets.only(top: 4),
                        child: CommentSkeleton(),
                      )
                    : CommentThread(
                        key: const ValueKey('comments-thread'),
                        comments: comments,
                        currentUid: uid,
                        onReply: _startReply,
                        onDelete: _confirmDelete,
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildComposer(String? uid) {
    if (uid == null) {
      return SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Z.surface,
            border: Border(top: BorderSide(color: Z.line)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text(
            'Войдите, чтобы оставлять комментарии.',
            textAlign: TextAlign.center,
            style: Z.text(12.5, w: FontWeight.w600, color: Z.ink3),
          ),
        ),
      );
    }
    return CommentComposer(
      postId: widget.post.id,
      uid: uid,
      controller: _composerController,
      focusNode: _composerFocus,
      replyTo: _replyTo,
      onCancelReply: () => setState(() => _replyTo = null),
      onSent: _onCommentSent,
    );
  }

  void _onCommentSent(MomentComment comment) {
    final wasReply = _replyTo != null;
    setState(() {
      if (wasReply) _replyTo = null;
      _optimistic.add(comment);
    });
    if (wasReply) return;
    // Корневой комментарий встаёт в конец списка — плавно доскроллим к нему.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }
}

class _CommentsError extends StatelessWidget {
  const _CommentsError({super.key});

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 18,
      lip: 0,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Z.secondarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.wifi_off_rounded, color: Z.onSecondarySoft),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Комментарии не загрузились. Проверьте соединение и попробуйте ещё раз.',
              style: Z.text(12.5, color: Z.ink2, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageUnavailable extends StatelessWidget {
  const _ImageUnavailable();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Z.primarySoft,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, size: 40, color: Z.ink2),
          const SizedBox(height: 8),
          Text(
            'Фото недоступно',
            style: Z.text(13, w: FontWeight.w700, color: Z.ink2),
          ),
        ],
      ),
    );
  }
}
