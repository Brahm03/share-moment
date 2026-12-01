import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/comment_tile.dart';
import '../../../../../widgets/zest_widgets.dart';

/// Moment View variant with the creator's stats (Maya Lin).
class CreatorMomentScreen extends StatefulWidget {
  const CreatorMomentScreen({super.key});

  @override
  State<CreatorMomentScreen> createState() => _CreatorMomentScreenState();
}

class _CreatorMomentScreenState extends State<CreatorMomentScreen> {
  double _pos = 0.35;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: ZPage(
        children: [
          ZHeader(
            title: 'Moment View',
            showBack: true,
            actions: const [ZIconButton(icon: Icons.search)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: ZBlock(
              radius: 28,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 120,
                    child: Container(
                      decoration: BoxDecoration(gradient: Z.artGradient(1)),
                      child: const Stack(
                        children: [
                          Center(child: Icon(Icons.landscape_outlined, size: 34, color: Z.artInk)),
                          Positioned(
                            right: 10,
                            top: 10,
                            child: Row(children: [
                              ZIconButton(icon: Icons.favorite_border, size: 34, iconSize: 16),
                              SizedBox(width: 6),
                              ZIconButton(icon: Icons.bookmark_border, size: 34, iconSize: 16),
                              SizedBox(width: 6),
                              ZIconButton(icon: Icons.share_outlined, size: 34, iconSize: 16),
                            ]),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(height: 2, color: Z.ink),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Maya Lin', style: Z.display(30)),
                        const SizedBox(height: 8),
                        const ZBadge('@mayalin · Setlog Creator',
                            fill: Z.primarySoft, color: Z.onPrimarySoft, size: 11.5),
                        const SizedBox(height: 12),
                        const Row(
                          children: [
                            Expanded(child: _Stat('12.4K', 'followers', Z.primarySoft, Z.onPrimarySoft)),
                            SizedBox(width: 8),
                            Expanded(child: _Stat('842', 'following', Z.secondarySoft, Z.onSecondarySoft)),
                            SizedBox(width: 8),
                            Expanded(child: _Stat('128', 'moments', Z.tertiarySoft, Z.onTertiarySoft)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: ZBlock(
              radius: 28,
              gradient: Z.artGradient(2),
              padding: const EdgeInsets.fromLTRB(12, 22, 12, 14),
              child: Column(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: Z.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: Z.ink, width: 2),
                    ),
                    child: const Icon(Icons.play_arrow_rounded, size: 30, color: Z.ink),
                  ),
                  const SizedBox(height: 16),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 8,
                      activeTrackColor: Z.primary,
                      inactiveTrackColor: Z.surface,
                      thumbColor: Z.surface,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                    ),
                    child: Slider(value: _pos, onChanged: (v) => setState(() => _pos = v)),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('4 comments', style: Z.text(13, w: FontWeight.w800, color: Z.ink2)),
                const SizedBox(height: 12),
                const CommentTile(
                  author: 'liam_vfx',
                  time: '1h',
                  text: 'That color grading is unreal! What LUT did you use for the highlights?',
                  likes: 12,
                  avatarTone: 3,
                ),
                const CommentTile(
                  author: 'Maya Lin',
                  time: '45m',
                  text: 'Thanks Liam! It is a tweaked version of the Portra 400 preset in Setlog.',
                  likes: 5,
                  reply: true,
                  avatarTone: 1,
                ),
                const CommentInput(hint: 'Add a comment…'),
                const SizedBox(height: 18),
                Text(
                  'Captured during golden hour at the Brooklyn Navy Yard rooftop shoot. We spent three hours waiting for the perfect overcast light to bounce off the glass facade.',
                  style: Z.text(14, w: FontWeight.w500, color: Z.ink2, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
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
