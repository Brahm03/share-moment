import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

/// Анимированный эквалайзер — знак того, что трек играет.
class MusicWave extends StatefulWidget {
  const MusicWave({
    super.key,
    this.color,
    this.size = 18,
    this.bars = 3,
    this.animate = true,
  });

  final Color? color;
  final double size;
  final int bars;
  final bool animate;

  @override
  State<MusicWave> createState() => _MusicWaveState();
}

class _MusicWaveState extends State<MusicWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant MusicWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barWidth = widget.size * 0.16;
    final gap = widget.size * 0.11;
    return SizedBox(
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < widget.bars; i++)
                Padding(
                  padding: EdgeInsets.only(
                    right: i == widget.bars - 1 ? 0 : gap,
                  ),
                  child: Container(
                    width: barWidth,
                    height: _barHeight(i),
                    decoration: BoxDecoration(
                      color: widget.color ?? Z.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  double _barHeight(int index) {
    final minH = widget.size * 0.28;
    final maxH = widget.size;
    if (!widget.animate) {
      final mid = 0.5 + 0.35 * (index % 2 == 0 ? 1 : -0.4);
      return minH + (maxH - minH) * mid;
    }
    final phase = index / widget.bars;
    final t = (_controller.value + phase) % 1.0;
    final wave = 0.5 - 0.5 * math.cos(2 * math.pi * t);
    return minH + (maxH - minH) * wave;
  }
}
