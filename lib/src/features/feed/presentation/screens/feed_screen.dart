import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/post_card.dart';
import '../../../../../widgets/zest_widgets.dart';
import '../../../moment_view/presentation/screens/moment_view_screen.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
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
    void openMoment() => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const MomentViewScreen()));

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
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => _TabPill(
              label: _tabs[i].$1,
              count: _tabs[i].$2,
              on: i == _tab,
              onTap: () => setState(() => _tab = i),
            ),
          ),
        ),
        PostCard(
          author: 'Julian Vance',
          badge: 'Suggested',
          byline: 'Cinematographer',
          time: '18m',
          text:
              'Golden hour lighting on set today. Nothing beats natural lens flare when shooting 35mm film.',
          showFollow: true,
          tone: 0,
          avatarTone: 0,
          onTap: openMoment,
        ),
        PostCard(
          author: 'Sophie Martin',
          badge: 'Pinned',
          byline: 'Setlog Staff',
          time: '2h',
          text:
              'Welcome to Setlog! Share your first photo or video moment with the community today.',
          showFollow: true,
          tone: 0,
          icon: Icons.play_circle_outline,
          avatarTone: 1,
          onTap: openMoment,
        ),
        const SizedBox(height: 16),
        for (int i = 0; i < _creators.length; i++)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ZBlock(
              radius: 24,
              onTap: openMoment,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ZAvatar(size: 48, tone: i + 1),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_creators[i].$1, style: Z.text(15, w: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          _creators[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2),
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
            style: Z.text(14, w: FontWeight.w800, color: on ? Z.onPrimary : Z.ink3),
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
