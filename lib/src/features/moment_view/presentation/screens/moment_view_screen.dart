import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/comment_tile.dart';
import '../../../../../widgets/zest_widgets.dart';

/// Moment View (crew, related moments, comments, capture details).
class MomentViewScreen extends StatelessWidget {
  const MomentViewScreen({super.key});

  static const _crew = <(String, String, String)>[
    ('Marcus Vance', 'Director of Photography', 'Verified Creator · @marcusv'),
    ('Chloe Kim', 'Gaffer', 'Crew · @chloekim'),
    ('Soundtrack: Midnight Echo', 'Original Composition', 'Audio · 128 bpm'),
  ];

  static const _related = <(String, String, String)>[
    ('Analog Grain Experiment #4', 'Film Photography', 'Nov 24 · 980 likes'),
    ('BTS: Night Shoot in Chinatown', 'Short Video Clip', 'Nov 20 · 2.1k views'),
    ('Studio Lighting Setup v2', 'Behind the Scenes', 'Nov 15 · 1.5k likes'),
  ];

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
          // Banner card
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: ZBlock(
              radius: 28,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 130,
                    child: Container(
                      decoration: BoxDecoration(gradient: Z.artGradient(1)),
                      child: const Stack(
                        children: [
                          Center(child: Icon(Icons.landscape_outlined, size: 34, color: Z.artInk)),
                          Positioned(
                            right: 10,
                            top: 10,
                            child: Row(children: [
                              ZIconButton(icon: Icons.bookmark_border, size: 34, iconSize: 16),
                              SizedBox(width: 6),
                              ZIconButton(icon: Icons.share_outlined, size: 34, iconSize: 16),
                              SizedBox(width: 6),
                              ZIconButton(icon: Icons.more_horiz, size: 34, iconSize: 16),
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
                        Text('Elena Rostova', style: Z.display(30)),
                        const SizedBox(height: 8),
                        const ZBadge('Published 2 hours ago · Brooklyn Studio',
                            fill: Z.primarySoft, color: Z.onPrimarySoft, size: 11.5),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Video block
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _VideoPlayer(),
          ),
          // Crew
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                for (int i = 0; i < _crew.length; i++) ...[
                  if (i > 0) const ZDash(),
                  _rowItem(i, _crew[i]),
                ],
                const SizedBox(height: 14),
                for (int i = 0; i < _related.length; i++) ...[
                  if (i > 0) const ZDash(),
                  _rowItem(i, _related[i], square: true),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('84 comments', style: Z.text(13, w: FontWeight.w800, color: Z.ink2)),
                const SizedBox(height: 12),
                const CommentTile(
                  author: 'Marcus Vance',
                  time: '1h',
                  text: 'The color grading on the highlights here is incredible. What LUT did you use?',
                  likes: 14,
                ),
                const CommentTile(
                  author: 'Elena Rostova',
                  time: '45m',
                  text: 'Thanks Marcus! Just a custom rec709 conversion with some pushed warmth.',
                  likes: 8,
                  reply: true,
                  avatarTone: 1,
                ),
                const CommentInput(hint: 'Add a comment as Alex Chen…'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text('Capture Details', style: Z.display(24)),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ZBlock(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _Detail('CAMERA', 'Sony FX3'),
                  ZDash(),
                  _Detail('LENS', '35mm f/1.4 GM'),
                  ZDash(),
                  _Detail('LOCATION', 'Greenpoint Waterfront'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowItem(int i, (String, String, String) it, {bool square = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          if (square)
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: Z.artGradient(i + 1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Z.ink, width: 2),
              ),
              child: const Icon(Icons.landscape_outlined, size: 20, color: Z.artInk),
            )
          else
            ZAvatar(size: 52, tone: i + 1),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(it.$1, style: Z.text(14, w: FontWeight.w800)),
                Text(it.$2, style: Z.text(12, w: FontWeight.w700, color: Z.ink2)),
                Text(it.$3, style: Z.text(11, w: FontWeight.w600, color: Z.ink3)),
              ],
            ),
          ),
          const ZIconButton(
            icon: Icons.chevron_right,
            tone: ZTone.primary,
            size: 32,
            iconSize: 18,
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Z.text(10.5, w: FontWeight.w800, color: Z.ink3).copyWith(letterSpacing: 0.8)),
          const SizedBox(height: 2),
          Text(value, style: Z.text(15, w: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Teal video block with play button and scrubber.
class _VideoPlayer extends StatefulWidget {
  const _VideoPlayer();

  @override
  State<_VideoPlayer> createState() => _VideoPlayerState();
}

class _VideoPlayerState extends State<_VideoPlayer> {
  double _pos = 0.3;
  bool _playing = false;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 28,
      gradient: Z.artGradient(2),
      padding: const EdgeInsets.fromLTRB(12, 22, 12, 14),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => setState(() => _playing = !_playing),
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Z.surface,
                shape: BoxShape.circle,
                border: Border.all(color: Z.ink, width: 2),
              ),
              child: Icon(_playing ? Icons.pause : Icons.play_arrow_rounded,
                  size: 30, color: Z.ink),
            ),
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
    );
  }
}
