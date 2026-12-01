import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import '../../../../../widgets/zest_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static const _items = <(String, String, String)>[
    ('Maya Lin', 'Liked your photo from Tokyo Station', '2m ago · Like'),
    ('Liam Vance', 'Commented: This ramen spot is iconic', '14m ago · Comment'),
    ('Setlog Official', 'Your video hit 10k views on the Explore feed', '1h ago · Milestone'),
    ('Zoe Ramirez', 'Started following @alexchen', '3h ago · Follow'),
    ('Noah Kim', 'Liked your short video of Shibuya Crossing', '5h ago · Like'),
    ('Film Club Community', 'Mentioned you in a post: Best of Setlog Week 48', '1d ago · Mention'),
    ('Chloe Bennett', 'Commented: What camera rig are you using?', '1d ago · Comment'),
    ('Google Sign-In', 'New login recognized from iPhone 16 Pro', '2d ago · Security'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: ZPage(
        children: [
          ZHeader(
            title: 'Notifications',
            showBack: true,
            actions: const [ZIconButton(icon: Icons.search)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ZBlock(
              radius: 28,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (int i = 0; i < _items.length; i++) ...[
                    if (i > 0) const ZDash(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          ZAvatar(size: 44, tone: i),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_items[i].$1, style: Z.text(14, w: FontWeight.w800)),
                                const SizedBox(height: 2),
                                Text(
                                  _items[i].$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                                ),
                                const SizedBox(height: 2),
                                Text(_items[i].$3,
                                    style: Z.text(11, w: FontWeight.w600, color: Z.ink3)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const ZChevron(),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
