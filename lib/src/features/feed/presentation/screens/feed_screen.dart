import 'package:cached_network_image/cached_network_image.dart';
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
    return BlocProvider<FeedBloc>(
      create: (context) =>
          FeedBloc(momentRepository: context.read<MomentRepository>())
            ..add(const FeedStarted()),
      child: const _FeedView(),
    );
  }
}

class _FeedView extends StatefulWidget {
  const _FeedView();

  @override
  State<_FeedView> createState() => _FeedViewState();
}

class _FeedViewState extends State<_FeedView> {
  int _tab = 0;

  static const _tabs = <(String, String)>[
    ('Following', '310'),
    ('Discover', '1.4k'),
    ('Nearby', '45'),
  ];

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
                  child: Text(
                    state.errorMessage ?? 'Не удалось загрузить ленту',
                    style: Z.text(13, color: Z.ink2),
                  ),
                );
              case FeedStatus.loaded:
                if (state.posts.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
                    child: Text(
                      'Пока нет моментов. Опубликуйте первый!',
                      style: Z.text(13, color: Z.ink2),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final post in state.posts)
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
                      const Center(child: CircularProgressIndicator()),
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