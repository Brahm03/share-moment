import 'package:flutter/material.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SocialAuthSection extends StatelessWidget {
  const SocialAuthSection({
    super.key,
    this.onGoogleTap,
    this.onAppleTap,
  });

  final VoidCallback? onGoogleTap;
  final VoidCallback? onAppleTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ZButton(
          label: 'Continue with Google',
          icon: Icons.public,
          onTap: onGoogleTap,
        ),
        const SizedBox(height: 12),
        ZButton(
          label: 'Continue with Apple',
          icon: Icons.apple,
          onTap: onAppleTap,
        ),
      ],
    );
  }
}