import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/zest_widgets.dart';

class ShareMomentScreen extends StatelessWidget {
  const ShareMomentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: ZPage(
        children: [
          ZHeader(
            title: 'Share Moment',
            showBack: true,
            actions: const [ZIconButton(icon: Icons.search)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('New Setlog Moment', style: Z.display(24)),
                const SizedBox(height: 16),
                const ZField(
                  label: 'Caption',
                  hint: 'Golden hour filming behind the scenes on set today...',
                  maxLines: 4,
                  helper: 'Add context for your followers',
                ),
                const SizedBox(height: 16),
                const ZField(
                  label: 'Audience',
                  hint: 'Everyone',
                  trailing: Icons.expand_more,
                  helper: 'Control who can see this upload',
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const ZButton(
                      label: 'Attach file',
                      icon: Icons.upload_outlined,
                      small: true,
                      block: false,
                    ),
                    const SizedBox(width: 12),
                    Text('Max 10MB', style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3)),
                  ],
                ),
                const SizedBox(height: 24),
                ZButton(
                  label: 'Publish Now',
                  trailingIcon: Icons.arrow_forward,
                  tone: ZTone.primary,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
