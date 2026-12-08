import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/features/feed/presentation/bloc/feed_bloc.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/post_actions_bar.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
import 'package:share_moment/src/features/profile/presentation/screens/suggested_profile_screen.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../moment_view/presentation/screens/moment_post_detail_screen.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key, this.refreshSignal});

  /// Внешний сигнал (например, повторный тап по вкладке «Feed»),
  /// при срабатывании которого лента прокручивается вверх и обновляется.
  final Listenable? refreshSignal;

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return BlocProvider<FeedBloc>(
      create: (context) =>
          FeedBloc(momentRepository: context.read<MomentRepository>())
            ..add(FeedStarted(currentUid: currentUid)),
      child: const _FeedView(),
    );
  }
}

class _FeedView extends StatelessWidget {
  const _FeedView();

  static const _creators = <(String, String)>[
    ('Maya Lin', '342 posts · 12.4k followers · Tokyo, Japan'),
    ('Marcus Brody', '128 posts · 8.9k followers · London, UK'),
    ('Elena Rostova', '215 posts · 15.1k followers · Berlin, Germany'),
  ];
      create: (context) => FeedBloc(
        momentRepository: context.read<MomentRepository>(),
        userFirestoreService: context.read<UserFirestoreService>(),
      )..add(const FeedStarted()),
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
  int _tab = 0;
  final ScrollController _scroll = ScrollController();
  final GlobalKey<RefreshIndicatorState> _refreshKey =
      GlobalKey<RefreshIndicatorState>();

  static const _tabs = <(String, String)>[
    ('Following', '310'),
    ('Discover', '1.4k'),
    ('Nearby', '45'),
  ];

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
      if (state.status == FeedStatus.loaded &&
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
        builder: (_) => SuggestedProfileScreen(user: user),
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
    void openMoment(List<MomentPost> posts, int index) =>
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MomentPostDetailScreen(posts: posts, initialIndex: index),
          ),
        );

    return RefreshIndicator(
      key: _refreshKey,
      onRefresh: _refreshFeed,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: ZPage(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ZHeader(
              titleWidget: Row(
                children: [
                  const ZMark(size: 40),
                  const SizedBox(width: 12),
                  Text('Setlog', style: Z.display(24)),
                ],
              ),
              actions: [
                const ZIconButton(icon: Icons.search),
                ZIconButton(
                  icon: Icons.notifications_none,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const ZSearch(hint: 'Search creators, tags, or moments'),
            // Tabs
            SizedBox(
              height: 54,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                itemCount: _tabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => _TabPill(
                  label: _tabs[i].$1,
                  count: _tabs[i].$2,
                  on: i == _tab,
                  onTap: () => setState(() => _tab = i),
                ),
              ),
            ),
            BlocBuilder<FeedBloc, FeedState>(
              builder: (context, state) {
                switch (state.status) {
                  case FeedStatus.initial:
                  case FeedStatus.loading:
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  case FeedStatus.failure:
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                      child: ZBlock(
                        radius: 20,
                        padding: const EdgeInsets.all(16),
                        onTap: () =>
                            context.read<FeedBloc>().add(const FeedStarted()),
                        child: Row(
                          children: [
                            const Icon(Icons.refresh_rounded, color: Z.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                state.errorMessage ??
                                    'Не удалось загрузить ленту',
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
              },
            ),
          ],
        ),
        const ZSearch(hint: 'Search creators, tags, or moments'),
        BlocBuilder<FeedBloc, FeedState>(
          builder: (context, state) {
            final tabs = <(String, String)>[
              ('Following', '${state.followingPosts.length}'),
              ('Discover', '${state.discoverPosts.length}'),
              ('Nearby', '45'),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    itemCount: tabs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => _TabPill(
                      label: tabs[i].$1,
                      count: tabs[i].$2,
                      on: i == state.tabIndex,
                      onTap: () => context
                          .read<FeedBloc>()
                          .add(FeedTabChanged(i)),
                    ),
                  ),
                ),
                _buildFeedBody(context, state, openMoment),
              ],
            );
          },
      ),
    );
  }

  Widget _buildLoadedFeed(
    BuildContext context,
    FeedState state,
    void Function(List<MomentPost> posts, int index) openMoment,
  ) {
    final children = <Widget>[];
    if (state.posts.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Text(
            'Пока нет моментов. Опубликуйте первый!',
            style: Z.text(13, color: Z.ink2),
          ),
        ),
      );
      children.add(_suggestionBlock(context, state, 0));
    } else {
      for (var i = 0; i < state.posts.length; i++) {
        final post = state.posts[i];
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _MomentCard(
              post: post,
              onTap: () => openMoment(state.posts, i),
            ),
          ),
        );
        final postCount = i + 1;
        if (postCount % FeedBloc.pageSize == 0) {
          children.add(_suggestionBlock(context, state, postCount));
        }
      }

      if (!state.hasMore && state.posts.length % FeedBloc.pageSize != 0) {
        children.add(_suggestionBlock(context, state, state.posts.length));
      }
    }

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
                const Icon(Icons.refresh_rounded, color: Z.primary),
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
      children.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (!state.hasMore && state.posts.isNotEmpty) {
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
                decoration: const BoxDecoration(
                  color: Z.tertiarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: Z.onTertiarySoft,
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

  Widget _buildFeedBody(
    BuildContext context,
    FeedState state,
    void Function(MomentPost post) openMoment,
  ) {
    switch (state.status) {
      case FeedStatus.initial:
      case FeedStatus.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        );
      case FeedStatus.failure:
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Text(
            state.errorMessage ?? 'Не удалось загрузить ленту',
            style: Z.text(13, color: Z.ink2),
          ),
        );
      case FeedStatus.loaded:
        final posts = state.activePosts;
        if (posts.isEmpty) {
          final emptyText = state.tabIndex == 0
              ? 'Подпишитесь на авторов, чтобы видеть их публичные и приватные моменты.'
              : 'Пока нет моментов. Опубликуйте первый!';
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            child: Text(emptyText, style: Z.text(13, color: Z.ink2)),
          );
        }
        return Column(
          children: [
            for (final post in posts)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _MomentCard(
                  post: post,
                  onTap: () => openMoment(post),
                ),
              ),
          ],
        );
    }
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
        radius: 22,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _CreatorAvatar(name: name, photoUrl: user.photoUrl),
                const Spacer(),
                const Icon(Icons.north_east_rounded, size: 16, color: Z.ink3),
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
                borderRadius: BorderRadius.circular(999),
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
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: Z.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: Z.ink, width: 2),
      ),
      child: ClipOval(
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

/// Карточка поста из корневой коллекции `overall`.
class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.post, required this.onTap});

  final MomentPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 24,
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (post.fileUrl.isNotEmpty)
            ClipRRect(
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
                          child: const Icon(
                            Icons.broken_image_outlined,
                            color: Z.artInk,
                            size: 34,
                          ),
                        );
                      },
                      placeholder: (context, url) =>
                          const Center(child: CircularProgressIndicator()),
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
                            color: Z.ink,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Z.surface, width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 13,
                                color: Z.onPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Private',
                                style: Z.text(
                                  11,
                                  w: FontWeight.w800,
                                  color: Z.onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
            LikeablePostMedia(
              postId: post.id,
              onTap: onTap,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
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
                        color: Z.artGradient(0).colors.first,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: Z.artInk,
                          size: 34,
                        ),
                      );
                    },
                    placeholder: (context, url) =>
                        Center(child: CircularProgressIndicator()),
                  ),
                ),
              ),
            ),
          if (post.description.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                post.description,
                style: Z.text(13.5, w: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: post.userId.trim().isEmpty
                ? null
                : () => UserProfileScreen.open(context, uid: post.userId),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  const ZAvatar(size: 28, tone: 1),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: PostActionsBar(post: post, onCommentsTap: onTap),
          ),
        ],
      ),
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
              color: on ? Z.onPrimary : Z.ink3,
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