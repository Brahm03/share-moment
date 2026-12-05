import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SocialAuthSection extends StatelessWidget {
  const SocialAuthSection({
    super.key,
    this.onGoogleTap,
    this.onFacebookTap,
  });

  final VoidCallback? onGoogleTap;
  final VoidCallback? onFacebookTap;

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
        Platform.isAndroid ? ZButton(
          label: 'Continue with Facebook',
          icon: Icons.facebook,
          onTap: onFacebookTap,
        ) : SizedBox(),
      ],
    );
  }
}