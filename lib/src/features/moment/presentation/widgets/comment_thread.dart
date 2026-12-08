import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/photo_viewer.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

const double _kAvatar = 34;
const double _kGap = 10;
const double _kContentStart = _kAvatar + _kGap; // 42
const double _kBranchIndent =
    _kAvatar / 2 - 1; // 15 — линия под центром аватара
const double _kStubWidth = _kContentStart - _kAvatar / 2; // 26..27

/// Дерево комментариев в стиле YouTube: корневые комментарии и вложенные
/// ветки ответов с соединительными линиями и сворачиванием.
class CommentThread extends StatelessWidget {
  const CommentThread({
    super.key,
    required this.comments,
    required this.currentUid,
    required this.onReply,
    required this.onDelete,
  });

  final List<MomentComment> comments;
  final String? currentUid;
  final ValueChanged<MomentComment> onReply;
  final ValueChanged<MomentComment> onDelete;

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
                onReply: onReply,
                onDelete: onDelete,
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
    required this.onReply,
    required this.onDelete,
  });

  final MomentComment comment;
  final Map<String, List<MomentComment>> childrenByParent;
  final String? currentUid;
  final ValueChanged<MomentComment> onReply;
  final ValueChanged<MomentComment> onDelete;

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
          onReply: () => widget.onReply(widget.comment),
          onDelete: () => widget.onDelete(widget.comment),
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
                    onReply: widget.onReply,
                    onDelete: widget.onDelete,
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
    required this.onReply,
    required this.onDelete,
  });

  final List<MomentComment> children;
  final Map<String, List<MomentComment>> childrenByParent;
  final String? currentUid;
  final ValueChanged<MomentComment> onReply;
  final ValueChanged<MomentComment> onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: _kBranchIndent, top: 4),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 2.2,
              decoration: BoxDecoration(
                color: Z.primary.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < children.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _BranchStub(),
                      Expanded(
                        child: _Appear(
                          delay: Duration(milliseconds: (i.clamp(0, 8)) * 40),
                          child: _CommentNode(
                            key: ValueKey(children[i].id),
                            comment: children[i],
                            childrenByParent: childrenByParent,
                            currentUid: currentUid,
                            onReply: onReply,
                            onDelete: onDelete,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Горизонтальная «веточка» от вертикальной линии к аватару ответа.
class _BranchStub extends StatelessWidget {
  const _BranchStub();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _kStubWidth,
      height: _kAvatar,
      child: CustomPaint(painter: _BranchStubPainter()),
    );
  }
}

class _BranchStubPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Z.primary.withValues(alpha: 0.24)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final y = size.height / 2;
    final radius = math.min(8.0, size.width / 3);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(0, y - radius)
      ..quadraticBezierTo(0, y, radius, y)
      ..lineTo(size.width, y);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BranchStubPainter oldDelegate) => false;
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
              Text(
                expanded ? 'Скрыть ответы' : '$count ${_replyLabel(count)}',
                style: Z.text(12, w: FontWeight.w800, color: Z.primary),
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
    required this.onReply,
    required this.onDelete,
  });

  final MomentComment comment;
  final bool canDelete;
  final VoidCallback onReply;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = comment.userName.trim().isNotEmpty
        ? comment.userName.trim()
        : 'Setlog';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CommentAvatar(photoUrl: comment.userPhoto, seed: comment.userId),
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
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Z.text(13, w: FontWeight.w800),
                      ),
                    ),
                    if (comment.createdAt != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        context.formatRelativeTime(
                          comment.createdAt!,
                          now: DateTime.now(),
                        ),
                        style: Z.text(10.5, w: FontWeight.w600, color: Z.ink3),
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
                const SizedBox(height: 6),
                Row(
                  children: [
                    _MiniAction(
                      icon: Icons.reply,
                      label: 'Ответить',
                      onTap: onReply,
                    ),
                    const Spacer(),
                    if (canDelete)
                      _MiniAction(
                        icon: Icons.delete_outline,
                        label: 'Удалить',
                        danger: true,
                        onTap: onDelete,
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
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 15, color: color),
      label: Text(
        label,
        style: Z.text(11.5, w: FontWeight.w800, color: color),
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
