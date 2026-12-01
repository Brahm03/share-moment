import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../creator_moment/presentation/screens/creator_moment_screen.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  static const _items = <(String, String, String, int, IconData)>[
    ('Golden Gate Sunrise', 'Captured from Baker Beach with Fujifilm X-T5', '12.4k views', 0, Icons.pool),
    ('Tokyo Neon Rain', 'Shinjuku alleyways after midnight', '8.9k views', 1, Icons.landscape_outlined),
    ('Alpine Ridge Hike', 'First snow on the Matterhorn trail', '15.1k views', 2, Icons.map_outlined),
    ('Studio Portrait Session', 'Lighting setup with dual softboxes', '6.3k views', 3, Icons.landscape_outlined),
    ('Canyon Drone Shot', 'Zion National Park at golden hour', '21.4k views', 4, Icons.landscape_outlined),
    ('Vintage Film Grain Test', 'Portra 400 scanned on Noritsu', '4.5k views', 1, Icons.landscape_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return ZPage(
      children: [
        ZHeader(
          title: 'Explore',
          large: true,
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
        const ZSearch(hint: 'Search moments, creators, tags'),
        const SizedBox(height: 4),
        for (final it in _items)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: ZBlock(
              radius: 28,
              padding: const EdgeInsets.all(6),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CreatorMomentScreen()),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ZMedia(aspect: 16 / 10, tone: it.$4, icon: it.$5, radius: 22),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(it.$1, style: Z.display(20)),
                        const SizedBox(height: 4),
                        Text(it.$2, style: Z.text(12, w: FontWeight.w600, color: Z.ink2)),
                        const SizedBox(height: 6),
                        Text(it.$3, style: Z.text(11, w: FontWeight.w700, color: Z.ink3)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
