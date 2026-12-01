import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/post_card.dart';
import '../../../../../widgets/zest_widgets.dart';
import '../../../moment_view/presentation/screens/moment_view_screen.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const _grid = <(String, String, int, IconData)>[
    ('Golden Gate Sunrise', 'Shot on iPhone 15 Pro', 0, Icons.landscape_outlined),
    ('Downtown Coffee Shop', 'Brisk morning editing session', 1, Icons.landscape_outlined),
    ('Studio Lighting Setup', 'Behind the scenes rig check', 2, Icons.landscape_outlined),
    ('Autumn Alley Walk', 'Afternoon stroll in the park', 3, Icons.landscape_outlined),
    ('Night Skyline Timelapse', 'Long exposure testing', 4, Icons.landscape_outlined),
    ('Weekend Desk Setup', 'Minimalist gear arrangement', 1, Icons.delete_outline),
  ];

  @override
  Widget build(BuildContext context) {
    void openMoment() => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const MomentViewScreen()));

    return ZPage(
      children: [
        ZHeader(
          title: 'Profile',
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
        // Profile card
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: ZBlock(
            radius: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(height: 74, color: Z.primary),
                    const Positioned(
                      right: 10,
                      top: 10,
                      child: Row(children: [
                        ZIconButton(icon: Icons.settings_outlined, size: 34, iconSize: 16),
                        SizedBox(width: 6),
                        ZIconButton(icon: Icons.share_outlined, size: 34, iconSize: 16),
                        SizedBox(width: 6),
                        ZIconButton(icon: Icons.favorite_border, size: 34, iconSize: 16),
                      ]),
                    ),
                    const Positioned(
                      left: 14,
                      top: 34,
                      child: _BigAvatar(),
                    ),
                  ],
                ),
                const SizedBox(height: 52),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(FirebaseAuth.instance.currentUser != null ? FirebaseAuth.instance.currentUser!.email ?? 'No email' : "No user", style: Z.display(30)),
                      const SizedBox(height: 8),
                      const ZBadge('@alexchen · Setlog Creator',
                          fill: Z.primarySoft, color: Z.onPrimarySoft, size: 11.5),
                      const SizedBox(height: 12),
                       Row(
                        children: [
                          AnimatedContainer(
                            duration:  Duration(milliseconds: 300),
                            child: _Stat('45', 'Uploads', Z.primarySoft, Z.onPrimarySoft),
                          ),
                          SizedBox(width: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            child: _Stat('1,420', 'Followers', Z.secondarySoft, Z.onSecondarySoft),
                          ),
                          SizedBox(width: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            child: _Stat('310', 'Following', Z.tertiarySoft, Z.onTertiarySoft),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Metrics
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: const [
              _Metric(Icons.auto_awesome, ZTone.primary, 'Published Moments', '45'),
              ZDash(),
              _Metric(Icons.visibility_outlined, ZTone.secondary, 'Total Views', '24.8K'),
              ZDash(),
              _Metric(Icons.show_chart, ZTone.tertiary, 'Engagement Rate', '8.4%'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        PostCard(
          author: 'Alex Chen',
          badge: 'Pinned',
          byline: '@alexchen · Creator',
          time: '4h',
          text:
              'Testing out the new 4K upload feature on Setlog today. The compression quality is surprisingly crisp for quick field shares. Let me know what you think of the color grading!',
          icon: Icons.desktop_windows_outlined,
          reactions: '428 reactions',
          comments: '45 comments',
          onTap: openMoment,
        ),
        PostCard(
          author: 'Maya Lin',
          byline: '@mayalin · Photographer',
          time: '1d',
          text:
              'That golden hour lighting in your latest San Francisco clip is absolute perfection. What profile settings are you running on your mirrorless rig?',
          icon: Icons.play_circle_outline,
          reactions: '112 reactions',
          comments: '12 comments',
          avatarTone: 1,
          onTap: openMoment,
        ),
        // Moments grid
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: 0.66,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final g in _grid)
                ZBlock(
                  radius: 22,
                  padding: const EdgeInsets.all(5),
                  onTap: openMoment,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ZMedia(aspect: 1, tone: g.$3, icon: g.$4, radius: 16),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(g.$1,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Z.display(13)),
                            const SizedBox(height: 2),
                            Text(g.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Z.text(10, w: FontWeight.w600, color: Z.ink2)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Linked accounts
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
          child: Text('Linked Accounts', style: Z.display(24)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: const [
              _Linked(0, 'Google Account (alex.chen@gmail.com)'),
              ZDash(),
              _Linked(1, 'Apple ID (Connected)'),
              ZDash(),
              _Linked(2, 'Facebook Profile (Alex Chen)'),
            ],
          ),
        ),
        // Recent activity
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
          child: Text('Recent Activity History', style: Z.display(24)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: const [
              _Activity('Published new video Golden Gate Sunrise'),
              _Activity('Updated profile bio and social links'),
              _Activity('Linked Facebook account for authentication'),
              ZDash(),
              _Event('Sarah Jenkins', 'started following', 'Alex Chen', '12m ago', 0),
              _Event('Marcus Vance', 'liked your video', 'Golden Gate Sunrise', '1h ago', 1),
              _Event('Elena Rostova', 'commented on', 'Downtown Coffee Shop', '3h ago', 2),
            ],
          ),
        ),
      ],
    );
  }
}

class _BigAvatar extends StatelessWidget {
  const _BigAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: Z.avatarFills[1],
        shape: BoxShape.circle,
        border: Border.all(color: Z.ink, width: 2.5),
      ),
      child: const Icon(Icons.person_outline, size: 44, color: Z.artInk),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, this.fill, this.on);
  final String value;
  final String label;
  final Color fill;
  final Color on;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 16,
      lip: 3,
      fill: fill,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Text(value, style: Z.display(18, color: on)),
          Text(label, style: Z.text(10.5, w: FontWeight.w700, color: on)),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.icon, this.tone, this.label, this.value);
  final IconData icon;
  final ZTone tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Z.fill(tone),
              shape: BoxShape.circle,
              border: Border.all(color: Z.ink, width: 2),
            ),
            child: Icon(icon, size: 15, color: Z.on(tone)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: Z.text(12.5, w: FontWeight.w800))),
          Text(value, style: Z.display(26)),
        ],
      ),
    );
  }
}

class _Linked extends StatelessWidget {
  const _Linked(this.tone, this.title);
  final int tone;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: Z.artGradient(tone * 2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Z.ink, width: 2),
            ),
            child: const Icon(Icons.landscape_outlined, size: 20, color: Z.artInk),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: Z.text(13.5, w: FontWeight.w800))),
          const ZChevron(),
        ],
      ),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Z.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2))),
        ],
      ),
    );
  }
}

class _Event extends StatelessWidget {
  const _Event(this.who, this.verb, this.what, this.when, this.tone);
  final String who;
  final String verb;
  final String what;
  final String when;
  final int tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ZAvatar(size: 36, tone: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
                children: [
                  TextSpan(text: who, style: Z.text(12.5, w: FontWeight.w800)),
                  TextSpan(text: ' $verb '),
                  TextSpan(text: what, style: Z.text(12.5, w: FontWeight.w800)),
                ],
              ),
            ),
          ),
          Text(when, style: Z.text(11, w: FontWeight.w600, color: Z.ink3)),
        ],
      ),
    );
  }
}
