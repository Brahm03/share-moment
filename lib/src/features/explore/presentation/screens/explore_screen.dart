import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/post_actions_bar.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';

import '../../../../../widgets/shimmer_box.dart';
import '../../../../../widgets/zest_widgets.dart';
import '../../../feed/presentation/screens/feed_search_screen.dart';
import '../../../moment_view/presentation/screens/moment_post_detail_screen.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';

/// Экран исследования: показывает все публичные моменты в случайном порядке.
///
/// Выдача загружается и перемешивается один раз и не меняется при переходе
/// между вкладками. Перемешать её заново можно повторным тапом по вкладке
/// «Explore» (через [refreshSignal]) или кнопкой перемешивания. Поиск — тот
/// же, что и в ленте: строка открывает полноэкранный поиск с вкладками (Все,
/// Публикации, Люди, Хештеги, Музыка).
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.refreshSignal});

  /// Внешний сигнал (повторный тап по вкладке «Explore») — заново перемешивает
  /// ленту и уводит её на самый верх.
  final Listenable? refreshSignal;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const int _limit = 100;

  final math.Random _random = math.Random();
  final ScrollController _scroll = ScrollController();

  StreamSubscription<List<MomentPost>>? _subscription;

  /// Полный список постов в текущем случайном порядке.
  List<MomentPost> _pool = const [];

  String _orderKey = '';
  int _order = 0;
  bool _loading = true;
  Object? _error;

  /// Посты, для которых просмотр уже засчитан в текущем показе рекомендаций.
  final Set<String> _shownPostIds = <String>{};

  @override
  void initState() {
    super.initState();
    // Повторный тап по вкладке «Explore» в навбаре — перемешиваем список
    // заново и уводим его наверх. Обычный вход на вкладку сигнал не шлёт,
    // поэтому выдача не трогается: она загружается один раз.
    widget.refreshSignal?.addListener(_onExternalRefresh);
  }

  @override
  void didChangeDependencies() {
    _subscribe();
    super.didChangeDependencies();
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onExternalRefresh);
    _subscription?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _subscribe() {
    final repository = context.read<MomentRepository>();
    _subscription?.cancel();
    // Новая загрузка рекомендаций — просмотры считаем заново.
    _shownPostIds.clear();
    _subscription = repository
        .reelsFeedStream(limit: _limit)
        .listen(
          _onPosts,
          onError: (Object error) {
            if (!mounted) return;
            setState(() {
              _loading = false;
              _error = error;
            });
          },
        );
  }

  void _onPosts(List<MomentPost> posts) {
    if (!mounted) return;
    final idsKey = posts.map((p) => p.id).join('|');
    List<MomentPost> ordered;
    if (idsKey == _orderKey) {
      // Тот же набор постов — сохраняем порядок, но обновляем данные.
      final byId = {for (final p in posts) p.id: p};
      ordered = [
        for (final p in _pool)
          if (byId[p.id] != null) byId[p.id]!,
      ];
    } else {
      _orderKey = idsKey;
      ordered = [...posts]..shuffle(_random);
    }
    setState(() {
      _pool = ordered;
      _order++;
      _loading = false;
      _error = null;
    });
    _registerViews(posts);
  }

  /// Засчитывает просмотры постов, показанных в рекомендациях. Один пост
  /// считается один раз за показ: при обновлении вкладки список показов
  /// сбрасывается, и посты получают новые просмотры.
  void _registerViews(List<MomentPost> posts) {
    if (posts.isEmpty) return;
    final repository = context.read<MomentRepository>();
    final viewerUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    for (final post in posts) {
      if (post.id.isEmpty || !_shownPostIds.add(post.id)) continue;
      repository.registerView(
        postId: post.id,
        viewerUid: viewerUid,
        authorUid: post.userId,
      );
    }
  }

  void _onExternalRefresh() {
    if (!mounted || _pool.isEmpty) return;
    // Повторный тап по вкладке — список уезжает наверх и перемешивается
    // заново, поэтому просмотры считаем заново.
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    _shownPostIds.clear();
    setState(() {
      _pool = [..._pool]..shuffle(_random);
      _order++;
    });
    _registerViews(_pool);
  }

  void _shuffle() {
    if (_pool.isEmpty) {
      _subscribe();
      return;
    }
    setState(() {
      _pool = [..._pool]..shuffle(_random);
      _order++;
    });
  }

  void _openMoment(int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MomentPostDetailScreen(posts: _pool, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ZAdaptiveHeaderPage(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      header: ZHeader(
        title: 'Explore',
        large: true,
        actions: [
          _ShuffleButton(onTap: _shuffle),
          ZIconButton(
            icon: Icons.notifications_none,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
        ],
      ),
      children: [
        ZSearch(
          hint: 'Поиск: описание, автор, #хештег или музыка',
          onTap: () => FeedSearchScreen.open(context),
        ),
        _StatusRow(loading: _loading, count: _pool.length),
        const SizedBox(height: 4),
        ..._buildBody(),
      ],
    );
  }

  List<Widget> _buildBody() {
    if (_loading && _pool.isEmpty) {
      return const [_SkeletonCard(), _SkeletonCard(), _SkeletonCard()];
    }
    if (_error != null && _pool.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: ZBlock(
            radius: 20,
            padding: const EdgeInsets.all(16),
            onTap: () {
              setState(() => _loading = true);
              _subscribe();
            },
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, color: Z.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Не удалось загрузить моменты. Нажмите, чтобы повторить.',
                    style: Z.text(13, color: Z.ink2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    }
    if (_pool.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
          child: _EmptyState(
            icon: Icons.explore_outlined,
            title: 'Пока нет моментов',
            subtitle: 'Опубликуйте первый момент — он появится здесь.',
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < _pool.length; i++)
        Padding(
          padding: EdgeInsets.only(bottom: Z.isVk ? 8 : 10),
          child: _Reveal(
            key: ValueKey('$_order-${_pool[i].id}'),
            index: i,
            child: _ExploreCard(post: _pool[i], onTap: () => _openMoment(i)),
          ),
        ),
    ];
  }
}

/// Строка статуса: сколько моментов показано в случайном порядке.
class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.loading, required this.count});

  final bool loading;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 12, 0),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.4),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: Text(
          key: ValueKey('$count-$loading'),
          loading && count == 0
              ? 'Загрузка…'
              : '$count ${_plural(count)} в случайном порядке',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Z.text(11.5, w: FontWeight.w700, color: Z.ink3),
        ),
      ),
    );
  }

  static String _plural(int n) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return 'момент';
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
      return 'момента';
    }
    return 'моментов';
  }
}

/// Кнопка перемешивания: иконка крутится на 360° при каждом тапе.
class _ShuffleButton extends StatefulWidget {
  const _ShuffleButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ShuffleButton> createState() => _ShuffleButtonState();
}

class _ShuffleButtonState extends State<_ShuffleButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    Z.hapticTap();
    _controller.forward(from: 0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _handleTap,
      child: ZBlock(
        radius: Z.radiusPill,
        lip: vk ? 0 : 2,
        fill: vk ? Z.surface2 : null,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(
            child: RotationTransition(
              turns: CurvedAnimation(
                parent: _controller,
                curve: Curves.easeOutBack,
              ),
              child: Icon(Icons.shuffle_rounded, size: 19, color: Z.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Карточка момента: медиа, музыкальный стикер, хештеги, автор и действия — без боковых рамок.
class _ExploreCard extends StatefulWidget {
  const _ExploreCard({required this.post, required this.onTap});

  final MomentPost post;
  final VoidCallback onTap;

  @override
  State<_ExploreCard> createState() => _ExploreCardState();
}

class _ExploreCardState extends State<_ExploreCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final post = widget.post;
    final content =
        vk ? _buildVkContent(context, post) : _buildZestContent(context, post);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: () {
        Z.hapticTap();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.99 : 1,
        duration: Z.motionFast,
        curve: Z.motionCurve,
        child: Container(
          width: double.infinity,
          padding: vk
              ? const EdgeInsets.fromLTRB(14, 12, 14, 10)
              : const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: Z.surface,
            border: vk
                ? Border(
                    top: BorderSide(color: Z.cardBorder, width: 0.7),
                    bottom: BorderSide(color: Z.cardBorder, width: 0.7),
                  )
                : Border(
                    top: BorderSide(color: Z.outline, width: 1.5),
                    bottom: BorderSide(color: Z.outline, width: 2.5),
                  ),
          ),
          child: content,
        ),
      ),
    );
  }

  Widget _buildZestContent(BuildContext context, MomentPost post) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (post.fileUrl.isNotEmpty)
          LikeablePostMedia(
            postId: post.id,
            onTap: widget.onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: post.fileUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const ShimmerBox(radius: 0),
                      errorWidget: (_, _, _) => Container(
                        color: Z.artGradient(0).colors.first,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Z.artInk,
                          size: 34,
                        ),
                      ),
                    ),
                    if (post.music != null)
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: _MusicBadge(music: post.music!),
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (post.tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          _TagRow(tags: post.tags),
        ],
        if (post.description.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            post.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Z.text(13.5, w: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 10),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: post.userId.trim().isEmpty
              ? null
              : () => UserProfileScreen.open(context, uid: post.userId),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                ZUserAvatar(uid: post.userId, size: 28, tone: 1),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    post.authorName.trim().isNotEmpty
                        ? post.authorName.trim()
                        : 'Setlog',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(12, w: FontWeight.w700, color: Z.ink2),
                  ),
                ),
                if (post.uploadedTime != null)
                  Text(
                    context.formatRelativeTime(
                      post.uploadedTime!,
                      now: DateTime.now(),
                    ),
                    style: Z.text(11, w: FontWeight.w600, color: Z.ink3),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        PostActionsBar(post: post, onCommentsTap: widget.onTap),
      ],
    );
  }

  Widget _buildVkContent(BuildContext context, MomentPost post) {
    final authorLabel = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : 'Setlog';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: post.userId.trim().isEmpty
              ? null
              : () => UserProfileScreen.open(context, uid: post.userId),
          child: Row(
            children: [
              ZUserAvatar(uid: post.userId, size: 38, tone: 1),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authorLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.text(14.5, w: FontWeight.w700),
                    ),
                    if (post.uploadedTime != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        context.formatRelativeTime(
                          post.uploadedTime!,
                          now: DateTime.now(),
                        ),
                        style: Z.text(11.5, w: FontWeight.w500, color: Z.ink2),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.more_horiz_rounded, size: 20, color: Z.ink3),
            ],
          ),
        ),
        if (post.description.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            post.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Z.text(14.5, w: FontWeight.w500, height: 1.4),
          ),
        ],
        if (post.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          _TagRow(tags: post.tags),
        ],
        if (post.fileUrl.isNotEmpty) ...[
          const SizedBox(height: 10),
          LikeablePostMedia(
            postId: post.id,
            onTap: widget.onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: post.fileUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const ShimmerBox(radius: 0),
                      errorWidget: (_, _, _) => Container(
                        color: Z.surface2,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Z.ink3,
                          size: 34,
                        ),
                      ),
                    ),
                    if (post.music != null)
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: _MusicBadge(music: post.music!),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        PostActionsBar(post: post, onCommentsTap: widget.onTap),
      ],
    );
  }
}

/// Компактный «стеклянный» стикер музыки поверх медиа.
class _MusicBadge extends StatelessWidget {
  const _MusicBadge({required this.music});

  final MomentMusic music;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _cover(),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  music.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(12, w: FontWeight.w800, color: Colors.white),
                ),
                if (music.artist.trim().isNotEmpty)
                  Text(
                    music.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(
                      10.5,
                      w: FontWeight.w600,
                      color: Colors.white70,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.music_note_rounded, size: 14, color: Colors.white),
        ],
      ),
    );
  }

  Widget _cover() {
    final cover = music.coverUrl;
    return Container(
      width: 30,
      height: 30,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Z.surface2,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: cover != null && cover.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: cover,
              fit: BoxFit.cover,
              placeholder: (_, _) => const ShimmerBox(radius: 0),
              errorWidget: (_, _, _) => _fallback(),
            )
          : _fallback(),
    );
  }

  Widget _fallback() => DecoratedBox(
    decoration: BoxDecoration(gradient: Z.artGradient(3)),
    child: Center(
      child: Icon(Icons.music_note_rounded, size: 15, color: Z.artInk),
    ),
  );
}

/// Ряд хештегов с ограничением по количеству («+N» для скрытых).
class _TagRow extends StatelessWidget {
  const _TagRow({required this.tags});

  final List<String> tags;

  static const int _max = 4;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final shown = tags.take(_max).toList();
    final hidden = tags.length - shown.length;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in shown)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: Z.primarySoft,
              borderRadius: BorderRadius.circular(vk ? 8 : 999),
              border: vk ? null : Border.all(color: Z.outline, width: 1.4),
            ),
            child: Text(
              '#$tag',
              style: Z.text(
                11,
                w: vk ? FontWeight.w700 : FontWeight.w800,
                color: Z.onPrimarySoft,
              ),
            ),
          ),
        if (hidden > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: vk ? Z.surface2 : Z.surface,
              borderRadius: BorderRadius.circular(vk ? 8 : 999),
              border: vk ? null : Border.all(color: Z.line, width: 1.4),
            ),
            child: Text(
              '+$hidden',
              style: Z.text(
                11,
                w: vk ? FontWeight.w700 : FontWeight.w800,
                color: Z.ink3,
              ),
            ),
          ),
      ],
    );
  }
}

/// Появление карточки с лёгкой задержкой по индексу (эффект каскада).
class _Reveal extends StatefulWidget {
  const _Reveal({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: 46 * widget.index.clamp(0, 9));
    Future<void>.delayed(delay, () {
      if (mounted) _controller.forward();
    });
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
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}

/// Плейсхолдер карточки на время загрузки.
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Padding(
      padding: EdgeInsets.only(bottom: vk ? 8 : 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Z.surface,
          border: vk
              ? Border(
                  top: BorderSide(color: Z.cardBorder, width: 0.7),
                  bottom: BorderSide(color: Z.cardBorder, width: 0.7),
                )
              : Border(
                  top: BorderSide(color: Z.outline, width: 1.5),
                  bottom: BorderSide(color: Z.outline, width: 2.5),
                ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 5,
              child: ClipRRect(
                borderRadius: BorderRadius.all(
                  Radius.circular(vk ? 14 : 18),
                ),
                child: const ShimmerBox(radius: 0),
              ),
            ),
            const SizedBox(height: 12),
            const ShimmerBox(height: 12, width: 160, radius: 8),
            const SizedBox(height: 8),
            const ShimmerBox(height: 12, width: 100, radius: 8),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}

/// Пустое состояние с иконкой и подсказкой.
class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.92 + 0.08 * value, child: child),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Z.primarySoft,
              shape: Z.isVk ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: Z.isVk ? BorderRadius.circular(22) : null,
              border: Z.isVk ? null : Border.all(color: Z.outline, width: 2),
              boxShadow: Z.isVk
                  ? null
                  : [
                      BoxShadow(
                        color: Z.outline,
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
            ),
            child: Icon(icon, size: 34, color: Z.onPrimarySoft),
          ),
          const SizedBox(height: 16),
          Text(title, style: Z.display(20)),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Z.text(12.5, color: Z.ink2, height: 1.4),
          ),
        ],
      ),
    );
  }
}
