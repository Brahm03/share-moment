import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/photo_viewer.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

const double _kAvatar = 34;
const double _kGap = 10;
const double _kBranchIndent =
    _kAvatar / 2 - 1; // 16 — направляющая под центром аватара
const double _kRailWidth = 26; // от направляющей до аватара ответа

/// Дерево комментариев в стиле YouTube: корневые комментарии и вложенные
/// ветки ответов с соединительными линиями и сворачиванием.
class CommentThread extends StatelessWidget {
  const CommentThread({
    super.key,
    required this.comments,
    required this.currentUid,
    required this.postId,
    required this.onReply,
    required this.onDelete,
    required this.onAuthorTap,
  });

  final List<MomentComment> comments;
  final String? currentUid;

  /// id поста — нужен для подписок на лайки комментариев.
  final String postId;
  final ValueChanged<MomentComment> onReply;
  final ValueChanged<MomentComment> onDelete;

  /// Тап по аватару/имени комментатора — переход в его профиль.
  final ValueChanged<MomentComment> onAuthorTap;

  @override
  Widget build(BuildContext context) {
    if (comments.isEmpty) return const _EmptyComments();

    final ids = comments.map((c) => c.id).toSet();
    final childrenByParent = <String, List<MomentComment>>{};
    final roots = <MomentComment>[];
    for (final comment in comments) {
      final parent = comment.parentId;
      if (parent == null || !ids.contains(parent)) {
        roots.add(comment);
      } else {
        childrenByParent.putIfAbsent(parent, () => []).add(comment);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < roots.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
            child: _Appear(
              delay: Duration(milliseconds: (i.clamp(0, 8)) * 45),
              child: _CommentNode(
                key: ValueKey(roots[i].id),
                comment: roots[i],
                childrenByParent: childrenByParent,
                currentUid: currentUid,
                postId: postId,
                onReply: onReply,
                onDelete: onDelete,
                onAuthorTap: onAuthorTap,
              ),
            ),
          ),
      ],
    );
  }
}

class _CommentNode extends StatefulWidget {
  const _CommentNode({
    super.key,
    required this.comment,
    required this.childrenByParent,
    required this.currentUid,
    required this.postId,
    required this.onReply,
    required this.onDelete,
    required this.onAuthorTap,
  });

  final MomentComment comment;
  final Map<String, List<MomentComment>> childrenByParent;
  final String? currentUid;
  final String postId;
  final ValueChanged<MomentComment> onReply;
  final ValueChanged<MomentComment> onDelete;
  final ValueChanged<MomentComment> onAuthorTap;

  @override
  State<_CommentNode> createState() => _CommentNodeState();
}

class _CommentNodeState extends State<_CommentNode> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final children = widget.childrenByParent[widget.comment.id] ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CommentRow(
          comment: widget.comment,
          canDelete:
              widget.currentUid != null &&
              widget.comment.userId == widget.currentUid,
          postId: widget.postId,
          currentUid: widget.currentUid,
          onReply: () => widget.onReply(widget.comment),
          onDelete: () => widget.onDelete(widget.comment),
          onAuthorTap: () => widget.onAuthorTap(widget.comment),
        ),
        if (children.isNotEmpty)
          _RepliesToggle(
            count: children.length,
            expanded: _expanded,
            onTap: () => setState(() => _expanded = !_expanded),
          ),
        if (children.isNotEmpty)
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? _RepliesBranch(
                    children: children,
                    childrenByParent: widget.childrenByParent,
                    currentUid: widget.currentUid,
                    postId: widget.postId,
                    onReply: widget.onReply,
                    onDelete: widget.onDelete,
                    onAuthorTap: widget.onAuthorTap,
                  )
                : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }
}

/// Ветка ответов: вертикальная направляющая слева + горизонтальные «веточки»
/// к аватару каждого ответа.
class _RepliesBranch extends StatelessWidget {
  const _RepliesBranch({
    required this.children,
    required this.childrenByParent,
    required this.currentUid,
    required this.postId,
    required this.onReply,
    required this.onDelete,
    required this.onAuthorTap,
  });

  final List<MomentComment> children;
  final Map<String, List<MomentComment>> childrenByParent;
  final String? currentUid;
  final String postId;
  final ValueChanged<MomentComment> onReply;
  final ValueChanged<MomentComment> onDelete;
  final ValueChanged<MomentComment> onAuthorTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: _kBranchIndent, top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < children.length; i++)
            Stack(
              children: [
                // 1. Сам ответ, сдвинутый вправо от направляющей.
                Padding(
                  padding: EdgeInsets.only(
                    left: _kRailWidth,
                    bottom: i == children.length - 1 ? 0 : 10,
                  ),
                  child: _Appear(
                    delay: Duration(milliseconds: (i.clamp(0, 8)) * 40),
                    child: _CommentNode(
                      key: ValueKey(children[i].id),
                      comment: children[i],
                      childrenByParent: childrenByParent,
                      currentUid: currentUid,
                      postId: postId,
                      onReply: onReply,
                      onDelete: onDelete,
                      onAuthorTap: onAuthorTap,
                    ),
                  ),
                ),
                // 2. Вертикальная направляющая: у последнего ответа она
                // обрывается на уровне центра аватара, поэтому ветка выглядит
                // завершённой, а не «висящей» вниз.
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: i == children.length - 1 ? null : 0,
                  height: i == children.length - 1 ? _kAvatar / 2 : null,
                  child: Container(
                    width: 1.8,
                    decoration: BoxDecoration(
                      color: Z.primary.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                // 3. Плавный изгиб от направляющей к аватару ответа.
                const Positioned(
                  left: 0,
                  top: 0,
                  width: _kRailWidth,
                  height: _kAvatar / 2 + 1,
                  child: CustomPaint(painter: _RailCurvePainter()),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Изгиб направляющей ветки: короткий вертикальный отрезок и скруглённый
/// поворот вправо к аватару ответа.
class _RailCurvePainter extends CustomPainter {
  const _RailCurvePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Z.primary.withValues(alpha: 0.22)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    const x = 0.9;
    final y = size.height - 1;
    final radius = math.min(y * 0.6, size.width - x - 1);

    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x, y - radius)
      ..quadraticBezierTo(x, y, x + radius, y)
      ..lineTo(size.width, y);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RailCurvePainter oldDelegate) => false;
}

class _RepliesToggle extends StatelessWidget {
  const _RepliesToggle({
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  final int count;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, top: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: Z.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                expanded ? Icons.forum_rounded : Icons.forum_outlined,
                size: 16,
                color: Z.primary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  expanded ? 'Скрыть ответы' : '$count ${_replyLabel(count)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(12, w: FontWeight.w800, color: Z.primary),
                ),
              ),
              const SizedBox(width: 3),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: Z.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _replyLabel(int value) {
    final lastTwo = value % 100;
    final last = value % 10;
    if (lastTwo >= 11 && lastTwo <= 14) return 'ответов';
    if (last == 1) return 'ответ';
    if (last >= 2 && last <= 4) return 'ответа';
    return 'ответов';
  }
}

/// Карточка одного комментария или ответа.
class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.canDelete,
    required this.postId,
    required this.currentUid,
    required this.onReply,
    required this.onDelete,
    required this.onAuthorTap,
  });

  final MomentComment comment;
  final bool canDelete;
  final String postId;
  final String? currentUid;
  final VoidCallback onReply;
  final VoidCallback onDelete;
  final VoidCallback onAuthorTap;

  @override
  Widget build(BuildContext context) {
    final name = comment.userName.trim().isNotEmpty
        ? comment.userName.trim()
        : 'Setlog';
    final canOpenProfile = comment.userId.trim().isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: canOpenProfile ? onAuthorTap : null,
          child: _CommentAvatar(
            photoUrl: comment.userPhoto,
            seed: comment.userId,
          ),
        ),
        const SizedBox(width: _kGap),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 8),
            decoration: BoxDecoration(
              color: Z.surface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(6),
              ),
              border: Border.all(color: Z.line2, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: canOpenProfile ? onAuthorTap : null,
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(13, w: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (comment.createdAt != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          context.formatRelativeTime(
                            comment.createdAt!,
                            now: DateTime.now(),
                          ),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(
                            10.5,
                            w: FontWeight.w600,
                            color: Z.ink3,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (comment.hasText) ...[
                  const SizedBox(height: 4),
                  Text(
                    comment.text,
                    style: Z.text(13, w: FontWeight.w500, height: 1.45),
                  ),
                ],
                if (comment.hasGif || comment.hasImage) ...[
                  const SizedBox(height: 8),
                  _CommentMedia(
                    url: comment.imageUrl ?? comment.gifUrl!,
                    heroTag: 'comment_${comment.id}',
                  ),
                ],
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: _MiniAction(
                              icon: Icons.reply_rounded,
                              label: 'Ответить',
                              onTap: onReply,
                            ),
                          ),
                          if (canDelete) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: _MiniAction(
                                icon: Icons.delete_outline_rounded,
                                label: 'Удалить',
                                danger: true,
                                onTap: onDelete,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _CommentLikeButton(
                      postId: postId,
                      comment: comment,
                      uid: currentUid,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Лайк комментария в стиле лайка поста: мгновенная (оптимистичная) реакция,
/// синхронизированная с Firestore через потоковые подписки.
class _CommentLikeButton extends StatefulWidget {
  const _CommentLikeButton({
    required this.postId,
    required this.comment,
    required this.uid,
  });

  final String postId;
  final MomentComment comment;
  final String? uid;

  @override
  State<_CommentLikeButton> createState() => _CommentLikeButtonState();
}

class _CommentLikeButtonState extends State<_CommentLikeButton> {
  StreamSubscription<bool>? _likeSub;
  StreamSubscription<int>? _countSub;

  bool _liked = false;
  late int _count = widget.comment.likesCount;
  bool _busy = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _subscribe(reset: true);
  }

  @override
  void didUpdateWidget(covariant _CommentLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.comment.id != widget.comment.id ||
        oldWidget.postId != widget.postId ||
        oldWidget.uid != widget.uid) {
      _subscribe(reset: true);
    }
  }

  @override
  void dispose() {
    _likeSub?.cancel();
    _countSub?.cancel();
    super.dispose();
  }

  void _subscribe({required bool reset}) {
    _generation++;
    _likeSub?.cancel();
    _countSub?.cancel();
    final repository = context.read<MomentRepository>();
    final uid = widget.uid;
    if (reset) {
      _liked = false;
      _count = widget.comment.likesCount;
      _busy = false;
    }
    if (uid != null) {
      _likeSub = repository
          .isCommentLiked(
            postId: widget.postId,
            commentId: widget.comment.id,
            uid: uid,
          )
          .listen((liked) {
            if (!mounted || _busy) return;
            setState(() => _liked = liked);
          });
    }
    _countSub = repository
        .commentLikesCountStream(
          postId: widget.postId,
          commentId: widget.comment.id,
        )
        .listen((count) {
          if (!mounted || _busy) return;
          setState(() => _count = count);
        });
  }

  Future<void> _toggle() async {
    final uid = widget.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Войдите, чтобы ставить лайки.')),
        );
      return;
    }
    if (_busy) return;
    final generation = _generation;
    final next = !_liked;
    setState(() {
      _busy = true;
      _liked = next;
      _count = math.max(0, _count + (next ? 1 : -1));
    });
    try {
      await context.read<MomentRepository>().toggleCommentLike(
        postId: widget.postId,
        commentId: widget.comment.id,
        uid: uid,
      );
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _liked = !next;
        _count = math.max(0, _count + (next ? -1 : 1));
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Не удалось поставить лайк: $error'),
            backgroundColor: Z.danger,
          ),
        );
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final liked = _liked;
    final color = liked ? const Color(0xFFFF2D55) : Z.ink3;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  liked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  key: ValueKey(liked),
                  size: 15,
                  color: color,
                ),
              ),
              if (_count > 0) ...[
                const SizedBox(width: 5),
                Text(
                  _likeLabel(_count),
                  style: Z.text(11.5, w: FontWeight.w800, color: color),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _likeLabel(int value) {
  if (value < 1000) return '$value';
  if (value < 1000000) {
    final k = value / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
  }
  final m = value / 1000000;
  return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
}

class _CommentMedia extends StatelessWidget {
  const _CommentMedia({required this.url, required this.heroTag});

  final String url;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showPhotoViewer(context, url: url, heroTag: heroTag),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(220.0, constraints.maxWidth);
          final height = width * 0.68;
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Z.line2, width: 1),
              ),
              child: Hero(
                tag: heroTag,
                child: CachedNetworkImage(
                  imageUrl: url,
                  width: width,
                  height: height,
                  fit: BoxFit.cover,
                  placeholder: (_, _) =>
                      ShimmerBox(width: width, height: height, radius: 0),
                  errorWidget: (_, _, _) => SizedBox(
                    width: width,
                    height: height,
                    child: const ColoredBox(
                      color: Z.surface2,
                      child: Icon(Icons.broken_image_outlined, color: Z.ink3),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? Z.danger : Z.ink2;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(11.5, w: FontWeight.w800, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentAvatar extends StatelessWidget {
  const _CommentAvatar({required this.photoUrl, required this.seed});

  final String photoUrl;
  final String seed;

  @override
  Widget build(BuildContext context) {
    final tone = seed.isEmpty ? 0 : seed.hashCode.abs();
    return Container(
      width: _kAvatar,
      height: _kAvatar,
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Z.primary.withValues(alpha: 0.22)),
      ),
      child: ClipOval(
        child: photoUrl.trim().isEmpty
            ? ZAvatar(size: _kAvatar - 3, tone: tone)
            : CachedNetworkImage(
                imageUrl: photoUrl,
                width: _kAvatar - 3,
                height: _kAvatar - 3,
                fit: BoxFit.cover,
                placeholder: (_, _) => ShimmerBox(
                  width: _kAvatar - 3,
                  height: _kAvatar - 3,
                  radius: 999,
                ),
                errorWidget: (_, _, _) =>
                    ZAvatar(size: _kAvatar - 3, tone: tone),
              ),
      ),
    );
  }
}

/// Плавное появление карточки комментария (fade + подъём + лёгкий scale).
class _Appear extends StatefulWidget {
  const _Appear({required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(curved),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
          child: widget.child,
        ),
      ),
    );
  }
}

class _EmptyComments extends StatelessWidget {
  const _EmptyComments();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Z.primarySoft,
              borderRadius: BorderRadius.circular(21),
            ),
            child: const Icon(
              Icons.forum_outlined,
              size: 27,
              color: Z.onPrimarySoft,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Начните разговор',
            textAlign: TextAlign.center,
            style: Z.text(14, w: FontWeight.w800, color: Z.ink),
          ),
          const SizedBox(height: 5),
          Text(
            'Здесь появятся комментарии и ответы к публикации.',
            textAlign: TextAlign.center,
            style: Z.text(12, w: FontWeight.w500, color: Z.ink3, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// Скелетон-плейсхолдер на время загрузки списка комментариев.
class CommentSkeleton extends StatelessWidget {
  const CommentSkeleton({super.key, this.items = 4});

  final int items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < items; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ShimmerBox(
                  width: _kAvatar,
                  height: _kAvatar,
                  radius: 999,
                ),
                const SizedBox(width: _kGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ShimmerBox(width: 120, height: 12, radius: 6),
                      const SizedBox(height: 8),
                      const ShimmerBox(height: 12, radius: 6),
                      const SizedBox(height: 6),
                      ShimmerBox(
                        width: i.isEven ? 180 : 140,
                        height: 12,
                        radius: 6,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
