import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_plus/share_plus.dart';

/// Медиа поста с поддержкой двойного тапа (лайк + пружинистая анимация сердца).
///
/// Одиночный тап открывает детальный экран ([onTap]), двойной — ставит лайк
/// и проигрывает анимацию сердца с расходящимся кольцом поверх медиа.
class LikeablePostMedia extends StatefulWidget {
  const LikeablePostMedia({
    super.key,
    required this.postId,
    required this.child,
    this.onTap,
  });

  final String postId;
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<LikeablePostMedia> createState() => _LikeablePostMediaState();
}

class _LikeablePostMediaState extends State<LikeablePostMedia>
    with TickerProviderStateMixin {
  final Map<int, _HeartParticle> _particles = {};
  final Random _random = Random();
  int _nextParticleId = 0;
  Offset? _doubleTapPosition;

  @override
  void dispose() {
    for (final particle in _particles.values) {
      particle.controller.dispose();
    }
    super.dispose();
  }

  void _onDoubleTapDown(TapDownDetails details) {
    _doubleTapPosition = details.localPosition;
  }

  void _onDoubleTap() {
    Z.hapticImpact();
    final position = _doubleTapPosition;
    _doubleTapPosition = null;
    if (position != null) _spawnHeart(position);
    _PostLikeRequests.request(widget.postId);
  }

  void _spawnHeart(Offset position) {
    final id = _nextParticleId++;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
    );
    final particle = _HeartParticle(
      position: position,
      tilt: (_random.nextDouble() - 0.5) * 0.42,
      controller: controller,
    );
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) return;
      setState(() => _particles.remove(id));
      controller.dispose();
    });
    setState(() => _particles[id] = particle);
    controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTapDown: _onDoubleTapDown,
      onDoubleTapCancel: () => _doubleTapPosition = null,
      onDoubleTap: _onDoubleTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          for (final particle in _particles.values)
            Positioned(
              left: particle.position.dx - 48,
              top: particle.position.dy - 48,
              width: 96,
              height: 96,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: particle.controller,
                  builder: (context, _) {
                    final t = particle.controller.value;
                    final rise = Curves.easeOutCubic.transform(t);
                    final opacity = t < 0.12
                        ? t / 0.12
                        : t < 0.58
                        ? 1.0
                        : (1 - t) / 0.42;
                    final scale = 0.38 + 0.72 * Curves.elasticOut.transform(t);
                    return Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -66 * rise),
                        child: Transform.rotate(
                          angle: particle.tilt * (1 - rise * 0.35),
                          child: Transform.scale(
                            scale: scale,
                            child: const Icon(
                              Icons.favorite_rounded,
                              size: 76,
                              color: Color(0xFFFF2D55),
                              shadows: [
                                Shadow(
                                  color: Color(0x99FF2D55),
                                  blurRadius: 24,
                                ),
                                Shadow(color: Colors.black45, blurRadius: 12),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeartParticle {
  const _HeartParticle({
    required this.position,
    required this.tilt,
    required this.controller,
  });

  final Offset position;
  final double tilt;
  final AnimationController controller;
}

/// Кнопки «Лайк / Комментарии / Поделиться» со счётчиками.
class PostActionsBar extends StatelessWidget {
  const PostActionsBar({super.key, required this.post, this.onCommentsTap});

  final MomentPost post;

  /// Открывает комментарии (на детальном экране — скролл к ветке комментариев).
  final VoidCallback? onCommentsTap;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (Z.isVk) {
      return Row(
        children: [
          _LikeAction(post: post, uid: uid),
          const SizedBox(width: 8),
          _CommentsAction(post: post, onTap: onCommentsTap),
          const SizedBox(width: 8),
          _ActionButton(
            icon: Icons.reply_rounded,
            count: post.sharesCount,
            label: 'Поделиться',
            onTap: () => sharePost(context, post),
          ),
          const Spacer(),
          _ViewsCount(post: post),
        ],
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _LikeAction(post: post, uid: uid),
        _CommentsAction(post: post, onTap: onCommentsTap),
        _ActionButton(
          icon: Icons.ios_share,
          count: post.sharesCount,
          label: 'Поделиться',
          onTap: () => sharePost(context, post),
        ),
        _ViewsCount(post: post),
      ],
    );
  }
}

/// Кнопка комментариев с живым счётчиком (`overall/{postId}/comments`).
///
/// Число берётся из потока, а не из статического [MomentPost.commentsCount],
/// поэтому счётчик в ленте всегда совпадает с детальным экраном.
class _CommentsAction extends StatefulWidget {
  const _CommentsAction({required this.post, this.onTap});

  final MomentPost post;
  final VoidCallback? onTap;

  @override
  State<_CommentsAction> createState() => _CommentsActionState();
}

class _CommentsActionState extends State<_CommentsAction> {
  StreamSubscription<int>? _subscription;
  late int _count = widget.post.commentsCount;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant _CommentsAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id) {
      _count = widget.post.commentsCount;
      _subscribe();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _subscription?.cancel();
    if (widget.post.id.isEmpty) return;
    _subscription = context
        .read<MomentRepository>()
        .commentsCountStream(widget.post.id)
        .listen((count) {
          if (mounted && count != _count) setState(() => _count = count);
        });
  }

  @override
  Widget build(BuildContext context) {
    return _ActionButton(
      icon: Icons.mode_comment_outlined,
      count: _count,
      label: 'Комментарии',
      onTap: widget.onTap ?? () {},
    );
  }
}

/// Счётчик просмотров поста: живой (`overall/{postId}.viewsCount`) и только
/// для чтения — без действия по тапу.
class _ViewsCount extends StatefulWidget {
  const _ViewsCount({required this.post});

  final MomentPost post;

  @override
  State<_ViewsCount> createState() => _ViewsCountState();
}

class _ViewsCountState extends State<_ViewsCount> {
  StreamSubscription<int>? _subscription;
  late int _count = widget.post.viewsCount;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant _ViewsCount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id) {
      _count = widget.post.viewsCount;
      _subscribe();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _subscribe() {
    _subscription?.cancel();
    if (widget.post.id.isEmpty) return;
    _subscription = context
        .read<MomentRepository>()
        .viewsCountStream(widget.post.id)
        .listen((count) {
          if (mounted && count != _count) setState(() => _count = count);
        });
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final countText = AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.18),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: Text(
        _formatCount(_count),
        key: ValueKey(_count),
        style: Z.text(
          vk ? 12 : 12.5,
          w: vk ? FontWeight.w600 : FontWeight.w800,
          color: Z.ink3,
        ),
      ),
    );

    if (vk) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_outlined, size: 15, color: Z.ink3),
          const SizedBox(width: 4),
          countText,
        ],
      );
    }

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Z.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Z.line, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.visibility_outlined, size: 17, color: Z.ink3),
          const SizedBox(width: 6),
          countText,
        ],
      ),
    );
  }
}

class _LikeAction extends StatelessWidget {
  const _LikeAction({required this.post, required this.uid});

  final MomentPost post;
  final String? uid;

  @override
  Widget build(BuildContext context) {
    return MomentLikeButton(
      post: post,
      uid: uid,
      builder: (context, liked, count, toggle) => _ActionButton(
        icon: liked ? Icons.favorite : Icons.favorite_border,
        count: count,
        label: 'Нравится',
        active: liked,
        bounce: true,
        onTap: toggle,
      ),
    );
  }
}

/// Лайк поста с мгновенной (оптимистичной) реакцией и аккуратной
/// синхронизацией с Firestore.
///
/// Внешний вид задаётся через [builder], поэтому одну и ту же логику
/// используют горизонтальная панель действий и вертикальный стек в стиле Reels.
class MomentLikeButton extends StatefulWidget {
  const MomentLikeButton({
    super.key,
    required this.post,
    required this.uid,
    required this.builder,
  });

  final MomentPost post;
  final String? uid;

  /// [liked] и [count] уже учитывают локальное состояние, а [toggle]
  /// переключает лайк мгновенно.
  final Widget Function(
    BuildContext context,
    bool liked,
    int count,
    VoidCallback toggle,
  )
  builder;

  @override
  State<MomentLikeButton> createState() => _MomentLikeButtonState();
}

class _MomentLikeButtonState extends State<MomentLikeButton> {
  StreamSubscription<bool>? _likeSubscription;
  StreamSubscription<int>? _countSubscription;
  StreamSubscription<String>? _requestSubscription;
  bool _confirmedLiked = false;
  int _confirmedCount = 0;
  bool? _optimisticLiked;
  int? _optimisticCount;
  bool _syncing = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _subscribe(reset: true);
  }

  @override
  void didUpdateWidget(covariant MomentLikeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid || oldWidget.post.id != widget.post.id) {
      _subscribe(reset: true);
    }
  }

  @override
  void dispose() {
    _likeSubscription?.cancel();
    _countSubscription?.cancel();
    _requestSubscription?.cancel();
    super.dispose();
  }

  void _subscribe({required bool reset}) {
    _generation++;
    _likeSubscription?.cancel();
    _countSubscription?.cancel();
    _requestSubscription?.cancel();
    final repository = context.read<MomentRepository>();
    final uid = widget.uid;
    if (reset) {
      _confirmedLiked = false;
      _confirmedCount = widget.post.likesCount;
      _optimisticLiked = null;
      _optimisticCount = null;
      _syncing = false;
    }
    _requestSubscription = _PostLikeRequests.stream.listen((postId) {
      if (postId == widget.post.id) _likeImmediately();
    });
    if (uid != null) {
      _likeSubscription = repository
          .isPostLiked(postId: widget.post.id, uid: uid)
          .listen((liked) {
            if (!mounted) return;
            if (_syncing) {
              _confirmedLiked = liked;
            } else {
              setState(() => _confirmedLiked = liked);
            }
          });
    }
    _countSubscription = repository.likesCountStream(widget.post.id).listen((
      count,
    ) {
      if (!mounted) return;
      if (_syncing) {
        _confirmedCount = count;
      } else {
        setState(() => _confirmedCount = count);
      }
    });
  }

  void _toggle() {
    final uid = widget.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Войдите, чтобы ставить лайки.')),
        );
      return;
    }
    final currentLiked = _optimisticLiked ?? _confirmedLiked;
    final currentCount = _optimisticCount ?? _confirmedCount;
    final nextLiked = !currentLiked;
    setState(() {
      _optimisticLiked = nextLiked;
      _optimisticCount = max(0, currentCount + (nextLiked ? 1 : -1));
    });
    _syncLikeState(uid);
  }

  void _likeImmediately() {
    final uid = widget.uid;
    if (uid == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Войдите, чтобы ставить лайки.')),
        );
      return;
    }
    if (_optimisticLiked ?? _confirmedLiked) return;

    final currentCount = _optimisticCount ?? _confirmedCount;
    setState(() {
      _optimisticLiked = true;
      _optimisticCount = currentCount + 1;
    });
    _syncLikeState(uid);
  }

  Future<void> _syncLikeState(String uid) async {
    if (_syncing) return;
    _syncing = true;
    final generation = _generation;

    while (mounted && generation == _generation) {
      final desired = _optimisticLiked;
      if (desired == null) break;

      if (desired == _confirmedLiked) {
        _clearOptimisticState();
        break;
      }

      try {
        await context.read<MomentRepository>().setPostLiked(
          postId: widget.post.id,
          uid: uid,
          liked: desired,
        );
        if (!mounted || generation != _generation) return;
        if (_confirmedLiked != desired) {
          _confirmedCount = max(0, _confirmedCount + (desired ? 1 : -1));
        }
        _confirmedLiked = desired;
      } catch (error) {
        if (!mounted || generation != _generation) return;
        if (_optimisticLiked == desired) {
          _clearOptimisticState();
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Не удалось поставить лайк: $error'),
                backgroundColor: Z.danger,
              ),
            );
          break;
        }
      }
    }

    if (generation == _generation) _syncing = false;
  }

  void _clearOptimisticState() {
    setState(() {
      _optimisticLiked = null;
      _optimisticCount = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      _optimisticLiked ?? _confirmedLiked,
      _optimisticCount ?? _confirmedCount,
      _toggle,
    );
  }
}

class _PostLikeRequests {
  static final StreamController<String> _controller =
      StreamController<String>.broadcast(sync: true);

  static Stream<String> get stream => _controller.stream;

  static void request(String postId) => _controller.add(postId);
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.icon,
    required this.count,
    required this.label,
    required this.onTap,
    this.active = false,
    this.bounce = false,
  });

  final IconData icon;
  final int count;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool bounce;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: 1.22,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 38,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.22,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 62,
    ),
  ]).animate(_bounce);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.bounce) {
      Z.hapticImpact();
      _bounce.forward(from: 0);
    } else {
      Z.hapticTap();
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final color = widget.active ? Z.onSecondarySoft : Z.ink2;

    final button = AnimatedContainer(
      duration: Z.motionFast,
      curve: Z.motionCurve,
      height: vk ? 32 : 36,
      padding: EdgeInsets.symmetric(horizontal: vk ? 11 : 12),
      decoration: BoxDecoration(
        color: widget.active ? Z.secondarySoft : Z.surface2,
        borderRadius: BorderRadius.circular(999),
        border: vk ? null : Border.all(color: Z.outline, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: animation,
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: Icon(
              widget.icon,
              key: ValueKey(widget.icon),
              size: vk ? 16 : 17,
              color: color,
            ),
          ),
          const SizedBox(width: 5),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.18),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: Text(
              _formatCount(widget.count),
              key: ValueKey(widget.count),
              style: Z.text(
                vk ? 12.5 : 12.5,
                w: vk ? FontWeight.w700 : FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      child: Semantics(
        button: true,
        label: widget.label,
        child: widget.bounce
            ? AnimatedBuilder(
                animation: _scale,
                builder: (context, child) {
                  return Transform.scale(scale: _scale.value, child: child);
                },
                child: button,
              )
            : button,
      ),
    );
  }
}

/// Системный шаринг описания и ссылки на файл + инкремент `sharesCount`.
Future<void> sharePost(BuildContext context, MomentPost post) async {
  final repository = context.read<MomentRepository>();
  final parts = <String>[
    if (post.description.trim().isNotEmpty) post.description.trim(),
    if (post.fileUrl.isNotEmpty) post.fileUrl,
  ];
  final text = parts.isEmpty ? 'Момент из Setlog' : parts.join('\n\n');

  try {
    final result = await SharePlus.instance.share(
      ShareParams(text: text, subject: 'Момент из Setlog'),
    );
    if (result.status == ShareResultStatus.success) {
      await repository.registerShare(post.id);
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Не удалось поделиться: $e'),
          backgroundColor: Z.danger,
        ),
      );
  }
}

String _formatCount(int value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return '$value';
}
