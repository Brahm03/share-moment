import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/features/feed/presentation/bloc/feed_bloc.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/post_actions_bar.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/notification/presentation/widgets/notification_bell_button.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
import 'package:share_moment/widgets/zest_shimmer.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'feed_search_screen.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key, this.refreshSignal});

  /// Внешний сигнал (например, повторный тап по вкладке «Feed»),
  /// при срабатывании которого лента прокручивается вверх и обновляется.
  final Listenable? refreshSignal;

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return BlocProvider<FeedBloc>(
      create: (context) => FeedBloc(
        momentRepository: context.read<MomentRepository>(),
        userFirestoreService: context.read<UserFirestoreService>(),
      )..add(FeedStarted(currentUid: currentUid)),
      child: _FeedView(refreshSignal: refreshSignal),
    );
  }
}

class _FeedView extends StatefulWidget {
  const _FeedView({required this.refreshSignal});

  final Listenable? refreshSignal;

  @override
  State<_FeedView> createState() => _FeedViewState();
}

class _FeedViewState extends State<_FeedView> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey<RefreshIndicatorState> _refreshKey =
      GlobalKey<RefreshIndicatorState>();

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
    _refreshKey.currentState?.show();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 520) {
      final bloc = context.read<FeedBloc>();
      final state = bloc.state;
      if (state.tabIndex != 0 &&
          state.status == FeedStatus.loaded &&
          state.hasMore &&
          !state.isLoadingMore &&
          state.pageError == null) {
        bloc.add(const FeedNextPageRequested());
      }
    }
    return false;
  }

  void _openProfile(BuildContext context, UserModel user) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UserProfileScreen(targetUid: user.uid),
      ),
    );
  }

  /// Мягкое обновление: посты остаются на экране, пока грузится новая
  /// первая страница — без резкого «пропадания» ленты.
  Future<void> _refreshFeed() async {
    final bloc = context.read<FeedBloc>();
    final tick = bloc.state.refreshTick;
    final completion = bloc.stream.firstWhere((s) => s.refreshTick != tick);
    bloc.add(const FeedRefreshed());
    await completion;
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    // Планшет без петли — центрируем ленту; двухэкранный — делим панелями.
    final bool hasHinge = ZLayout.hasHinge(context);
    final bool isTablet = ZLayout.isTablet(context);

    void openMoment(List<MomentPost> posts, int index) =>
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MomentPostDetailScreen(posts: posts, initialIndex: index),
          ),
        );

    final page = ZAdaptiveHeaderPage(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      refreshKey: _refreshKey,
      onRefresh: _refreshFeed,
      onScrollNotification: _onScroll,
      header: ZHeader(
        titleWidget: Row(
          children: [
            ZLogo(
              size: Z.isVk ? 34 : 46,
              rotation: Z.isVk ? 0 : -0.06,
            ),
            SizedBox(width: Z.isVk ? 10 : 12),
            Text('Setlog', style: Z.display(Z.isVk ? 22 : 24)),
          ],
        ),
        actions: [
          ZIconButton(
            icon: Icons.search_rounded,
            onTap: () => FeedSearchScreen.open(context),
          ),
          const NotificationBellButton(),
        ],
      ),
      children: [
        if (!Z.isVk)
          ZSearch(
            hint: 'Search creators, tags, or moments',
            onTap: () => FeedSearchScreen.open(context),
          ),
        BlocBuilder<FeedBloc, FeedState>(
          builder: (context, state) {
            final tabs = <(String, String)>[
              ('Following', '${state.followingPosts.length}'),
              ('Discover', '${state.discoverPosts.length}'),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: Z.isVk ? 46 : 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: Z.isVk
                        ? const EdgeInsets.fromLTRB(12, 4, 12, 6)
                        : const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    itemCount: tabs.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(width: Z.isVk ? 6 : 8),
                    itemBuilder: (_, i) => _TabPill(
                      label: tabs[i].$1,
                      count: tabs[i].$2,
                      on: i == state.tabIndex,
                      onTap: () {
                        Z.hapticTap();
                        context.read<FeedBloc>().add(FeedTabChanged(i));
                      },
                    ),
                  ),
                ),
                _buildFeedBody(context, state, currentUid, openMoment),
              ],
            );
          },
        ),
      ],
    );

    // Двухэкранный режим: лента — слева, подсказки авторов — справа,
    // так ни одна карточка не попадает под петлю.
    if (hasHinge) {
      return ZTwoPane(
        tabletStartWidth: 420,
        startPane: page,
        endPane: const _FeedHighlightsPane(),
      );
    }
    // Планшет без петли: аккуратная центрированная колонка.
    if (isTablet) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: page,
        ),
      );
    }
    return page;
  }

  Widget _buildFeedBody(
    BuildContext context,
    FeedState state,
    String currentUid,
    void Function(List<MomentPost> posts, int index) openMoment,
  ) {
    switch (state.status) {
      case FeedStatus.initial:
      case FeedStatus.loading:
        return const ZFeedSkeleton();
      case FeedStatus.failure:
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: ZBlock(
            radius: 20,
            padding: const EdgeInsets.all(16),
            onTap: () => context.read<FeedBloc>().add(
              FeedStarted(currentUid: currentUid),
            ),
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, color: Z.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    state.errorMessage ?? 'Не удалось загрузить ленту',
                    style: Z.text(13, color: Z.ink2),
                  ),
                ),
              ],
            ),
          ),
        );
      case FeedStatus.loaded:
        return _buildLoadedFeed(context, state, openMoment);
    }
  }

  Widget _buildLoadedFeed(
    BuildContext context,
    FeedState state,
    void Function(List<MomentPost> posts, int index) openMoment,
  ) {
    final isDiscover = state.tabIndex != 0;
    final posts = state.activePosts;
    final children = <Widget>[];

    if (posts.isEmpty) {
      final emptyText = state.tabIndex == 0
          ? 'Подпишитесь на авторов, чтобы видеть их публичные и приватные моменты.'
          : 'Пока нет моментов. Опубликуйте первый!';
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Text(emptyText, style: Z.text(13, color: Z.ink2)),
        ),
      );
      children.add(_suggestionBlock(context, state, 0));
    } else {
      for (var i = 0; i < posts.length; i++) {
        final post = posts[i];
        children.add(
          Padding(
            padding: EdgeInsets.only(bottom: Z.isVk ? 8 : 10),
            child: ZFadeIn(
              delay: Duration(milliseconds: (i % 5) * 40),
              child: _MomentCard(
                post: post,
                onTap: () => openMoment(posts, i),
              ),
            ),
          ),
        );
        final postCount = i + 1;
        if (isDiscover && postCount % FeedBloc.pageSize == 0) {
          children.add(_suggestionBlock(context, state, postCount));
        }
      }

      if (isDiscover && !state.hasMore && posts.length % FeedBloc.pageSize != 0) {
        children.add(_suggestionBlock(context, state, posts.length));
      }
    }

    if (isDiscover) {
      if (state.pageError != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: ZBlock(
              radius: 18,
              padding: const EdgeInsets.all(14),
              onTap: () =>
                  context.read<FeedBloc>().add(const FeedNextPageRequested()),
              child: Row(
                children: [
                  Icon(Icons.refresh_rounded, color: Z.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      state.pageError!,
                      style: Z.text(12, color: Z.ink2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      } else if (state.isLoadingMore) {
        children.add(const ZFeedSkeleton(cards: 1));
      } else if (!state.hasMore && posts.isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                "You're all caught up",
                style: Z.text(12, w: FontWeight.w700, color: Z.ink3),
              ),
            ),
          ),
        );
      }
    }

    return Column(children: children);
  }

  Widget _suggestionBlock(BuildContext context, FeedState state, int offset) {
    final users = state.suggestions[offset];
    if (users == null || users.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 0, 20),
      child: _CreatorSuggestions(
        key: ValueKey('creator-suggestions-$offset'),
        users: users,
        onUserTap: (user) => _openProfile(context, user),
      ),
    );
  }
}

class _CreatorSuggestions extends StatelessWidget {
  const _CreatorSuggestions({
    super.key,
    required this.users,
    required this.onUserTap,
  });

  final List<UserModel> users;
  final ValueChanged<UserModel> onUserTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 16, bottom: 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Z.isVk ? Z.primarySoft : Z.tertiarySoft,
                  shape: Z.isVk ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: Z.isVk ? BorderRadius.circular(10) : null,
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: Z.isVk ? Z.onPrimarySoft : Z.onTertiarySoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Creators to discover', style: Z.display(17)),
                    const SizedBox(height: 2),
                    Text(
                      'Discover a few new creators',
                      style: Z.text(10.5, w: FontWeight.w600, color: Z.ink3),
                    ),
                  ],
                ),
              ),
              Text(
                '${users.length} NEW',
                style: Z.text(9.5, w: FontWeight.w800, color: Z.primary),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 202,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 16, bottom: 4),
            itemCount: users.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final user = users[index];
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 320 + index * 90),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - value)),
                    child: child,
                  ),
                ),
                child: _CreatorSuggestionCard(
                  user: user,
                  onTap: () => onUserTap(user),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CreatorSuggestionCard extends StatelessWidget {
  const _CreatorSuggestionCard({required this.user, required this.onTap});

  final UserModel user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = user.displayName.trim().isEmpty
        ? 'Setlog Creator'
        : user.displayName.trim();
    return SizedBox(
      width: 154,
      child: ZBlock(
        radius: Z.isVk ? 16 : 22,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _CreatorAvatar(name: name, photoUrl: user.photoUrl),
                const Spacer(),
                Icon(Icons.north_east_rounded, size: 16, color: Z.ink3),
              ],
            ),
            const Spacer(),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Z.text(13, w: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              user.handle.isEmpty ? '@creator' : user.handle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Z.text(10.5, w: FontWeight.w600, color: Z.ink2),
            ),
            const SizedBox(height: 10),
            Container(
              height: 30,
              decoration: BoxDecoration(
                color: Z.primarySoft,
                borderRadius: BorderRadius.circular(Z.isVk ? 10 : 999),
              ),
              child: Center(
                child: Text(
                  'View profile',
                  style: Z.text(10, w: FontWeight.w800, color: Z.onPrimarySoft),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatorAvatar extends StatelessWidget {
  const _CreatorAvatar({required this.name, required this.photoUrl});

  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final url = photoUrl?.trim() ?? '';
    final vk = Z.isVk;
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: Z.primarySoft,
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(15) : null,
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : 2,
        ),
      ),
      child: vk
          ? ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: url.isEmpty
                  ? _initialsAvatar(initials)
                  : CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => _initialsAvatar(initials),
                    ),
            )
          : ClipOval(
              child: url.isEmpty
                  ? _initialsAvatar(initials)
                  : CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => _initialsAvatar(initials),
                    ),
            ),
    );
  }

  Widget _initialsAvatar(String initials) {
    return ColoredBox(
      color: Z.primarySoft,
      child: Center(
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: Z.text(15, w: FontWeight.w800, color: Z.onPrimarySoft),
        ),
      ),
    );
  }
}

/// Карточка поста из корневой коллекции `overall` без боковых рамок.
class _MomentCard extends StatefulWidget {
  const _MomentCard({required this.post, required this.onTap});

  final MomentPost post;
  final VoidCallback onTap;

  @override
  State<_MomentCard> createState() => _MomentCardState();
}

class _MomentCardState extends State<_MomentCard> {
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
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedNetworkImage(
                      imageUrl: post.fileUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, error, _) {
                        debugPrint(
                          'Moment image failed: post=${post.id}, '
                          'url=${post.fileUrl}, error=$error',
                        );
                        return Container(
                          color: Z.artGradient(0).colors.first,
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Z.artInk,
                            size: 34,
                          ),
                        );
                      },
                      placeholder: (context, url) => const ZShimmer(
                        child: ZSkeleton(
                          width: double.infinity,
                          height: double.infinity,
                          radius: 0,
                        ),
                      ),
                    ),
                    if (post.isPrivate)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Z.inverse,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Z.surface, width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 13,
                                color: Z.onInverse,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Private',
                                style: Z.text(
                                  11,
                                  w: FontWeight.w800,
                                  color: Z.onInverse,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        if (post.description.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            post.description,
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
                        : post.userId.isEmpty
                            ? 'Setlog'
                            : post.userId,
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
        const SizedBox(height: 12),
        PostActionsBar(post: post, onCommentsTap: widget.onTap),
      ],
    );
  }

  Widget _buildVkContent(BuildContext context, MomentPost post) {
    final authorLabel = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : post.userId.isEmpty
            ? 'Setlog'
            : post.userId;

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
              if (post.isPrivate)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Z.surface2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: Z.ink2,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Private',
                        style: Z.text(10.5, w: FontWeight.w600, color: Z.ink2),
                      ),
                    ],
                  ),
                )
              else
                Icon(Icons.more_horiz_rounded, size: 20, color: Z.ink3),
            ],
          ),
        ),
        if (post.description.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            post.description,
            style: Z.text(14.5, w: FontWeight.w500, height: 1.4),
          ),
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
                child: CachedNetworkImage(
                  imageUrl: post.fileUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, error, _) {
                    debugPrint(
                      'Moment image failed: post=${post.id}, '
                      'url=${post.fileUrl}, error=$error',
                    );
                    return Container(
                      color: Z.surface2,
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Z.ink3,
                        size: 34,
                      ),
                    );
                  },
                  placeholder: (context, url) => const ZShimmer(
                    child: ZSkeleton(
                      width: double.infinity,
                      height: double.infinity,
                      radius: 0,
                    ),
                  ),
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

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.count,
    required this.on,
    required this.onTap,
  });

  final String label;
  final String count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (Z.isVk) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: Z.motionFast,
          curve: Z.motionCurve,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: on ? Z.surface : Z.surface2.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(11),
            border: on ? Border.all(color: Z.cardBorder, width: 0.8) : null,
            boxShadow: on
                ? [
                    BoxShadow(
                      color: Z.glassShadow,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: Z.text(
                  13.5,
                  w: on ? FontWeight.w700 : FontWeight.w600,
                  color: on ? Z.ink : Z.ink2,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: on ? Z.primarySoft : Z.surface3,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  count,
                  style: Z.text(
                    11,
                    w: FontWeight.w700,
                    color: on ? Z.onPrimarySoft : Z.ink2,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final inner = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Z.text(
              14,
              w: FontWeight.w800,
              color: on ? Z.onInverse : Z.ink3,
            ),
          ),
          const SizedBox(width: 8),
          ZBadge(count),
        ],
      ),
    );
    return GestureDetector(
      onTap: onTap,
      child: on
          ? ZBlock(
              radius: 999,
              lip: 3,
              fill: Z.inverse,
              child: SizedBox(height: 42, child: Center(child: inner)),
            )
          : SizedBox(height: 42, child: Center(child: inner)),
    );
  }
}

/// Правая панель ленты на двухэкранных устройствах: подсказки авторов,
/// а при их отсутствии — спокойная подсказка. Контент целиком внутри панели,
/// поэтому не пересекает физическую петлю.
class _FeedHighlightsPane extends StatelessWidget {
  const _FeedHighlightsPane();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FeedBloc, FeedState>(
      builder: (context, state) {
        final users = state.suggestions[0] ?? const <UserModel>[];
        return ZSafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            children: [
              Text('Discover more', style: Z.display(20)),
              const SizedBox(height: 12),
              if (users.isEmpty)
                Text(
                  'Откройте момент из ленты слева.',
                  style: Z.text(13, color: Z.ink2),
                )
              else
                _CreatorSuggestions(
                  users: users,
                  onUserTap: (user) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => UserProfileScreen(targetUid: user.uid),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
