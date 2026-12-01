import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../notification/presentation/screens/notifications_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _push = true;
  bool _autoSave = false;
  bool _private = false;

  @override
  Widget build(BuildContext context) {
    return ZPage(
      children: [
        ZHeader(
          title: 'Settings',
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
        // Account card
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: ZBlock(
            radius: 28,
            fill: Z.primary,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Alex Chen', style: Z.display(32, color: Z.onPrimary)),
                const SizedBox(height: 10),
                const ZBadge('@alexchen', fill: Z.primarySoft, color: Z.onPrimarySoft, size: 12),
              ],
            ),
          ),
        ),
        _group([
          _row(
            icon: Icons.notifications_none,
            tone: ZTone.primary,
            title: 'Push Notifications',
            sub: 'Get alerts when friends comment on your moments',
            trailing: ZSwitch(value: _push, onChanged: (v) => setState(() => _push = v)),
          ),
          _row(
            icon: Icons.bookmark_border,
            tone: ZTone.secondary,
            title: 'Auto-Save to Camera Roll',
            sub: 'Save unedited captures to your device automatically',
            trailing: ZSwitch(value: _autoSave, onChanged: (v) => setState(() => _autoSave = v)),
          ),
          _row(
            icon: Icons.play_arrow_rounded,
            tone: ZTone.tertiary,
            title: 'Video Quality',
            sub: 'Default resolution for uploaded clips',
            trailing: _value('1080p 60fps'),
          ),
        ]),
        const SizedBox(height: 16),
        _group([
          _row(
            icon: Icons.person_outline,
            tone: ZTone.secondary,
            title: 'Connected Accounts',
            sub: 'Manage third-party login methods',
            trailing: _value('Google, Apple, Facebook'),
          ),
          _row(
            icon: Icons.lock_outline,
            tone: ZTone.tertiary,
            title: 'Private Account',
            sub: 'Only approved followers can view your feed',
            trailing: ZSwitch(value: _private, onChanged: (v) => setState(() => _private = v)),
          ),
          _row(
            icon: Icons.block,
            tone: ZTone.primary,
            title: 'Blocked Users',
            sub: 'Manage blocked profiles and hidden tags',
            trailing: _value('4 accounts'),
          ),
        ]),
      ],
    );
  }

  Widget _group(List<Widget> rows) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ZBlock(
        radius: 28,
        child: Column(
          children: [
            for (int i = 0; i < rows.length; i++) ...[
              if (i > 0) const ZDash(),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }

  Widget _value(String v) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 92),
            child: Text(
              v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: Z.text(11.5, w: FontWeight.w700, color: Z.ink2),
            ),
          ),
          const SizedBox(width: 6),
          const ZChevron(),
        ],
      );

  Widget _row({
    required IconData icon,
    required ZTone tone,
    required String title,
    required String sub,
    required Widget trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          ZIconTile(icon: icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Z.text(13.5, w: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(sub, style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );
  }
}
