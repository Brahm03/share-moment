import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/features/feed/presentation/bloc/feed_bloc.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../moment_view/presentation/screens/moment_post_detail_screen.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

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

  @override
  Widget build(BuildContext context) {
    void openMoment(MomentPost post) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MomentPostDetailScreen(post: post)),
    );

    return ZPage(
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
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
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
        const SizedBox(height: 8),
        for (int i = 0; i < _creators.length; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ZBlock(
              radius: 24,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ZAvatar(size: 48, tone: i + 1),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _creators[i].$1,
                          style: Z.text(15, w: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _creators[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(
                            11.5,
                            w: FontWeight.w600,
                            color: Z.ink2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const ZChevron(),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        const Center(
          child: ZButton(
            label: 'Load more',
            trailingIcon: Icons.expand_more,
            small: true,
            block: false,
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