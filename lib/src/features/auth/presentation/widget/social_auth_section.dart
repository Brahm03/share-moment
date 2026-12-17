import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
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
        if (!kIsWeb && Platform.isAndroid) ...[
          const SizedBox(height: 12),
          ZButton(
            label: 'Continue with Facebook',
            icon: Icons.facebook,
            onTap: onFacebookTap,
          ),
        ],
      ],
    );
  }
}
