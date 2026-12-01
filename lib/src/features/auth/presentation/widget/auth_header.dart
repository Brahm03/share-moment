import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 230,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned(
            left: 6,
            top: 14,
            child: Icon(Icons.star_rounded, size: 46, color: Z.secondary),
          ),
          Positioned(
            right: 26,
            top: 18,
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: Z.tertiary,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const Positioned(
            right: 70,
            top: 78,
            child: Icon(Icons.auto_awesome, size: 22, color: Z.primary),
          ),
          Positioned(
            top: 26,
            child: Transform.rotate(angle: -0.12, child: const ZMark(size: 76)),
          ),
          Positioned(
            bottom: 10,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Text(title, textAlign: TextAlign.center, style: Z.display(32)),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Z.text(
                    13.5,
                    w: FontWeight.w600,
                    color: Z.ink2,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}