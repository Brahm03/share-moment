import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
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
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    required this.sub,
    required this.trailing,
    this.titleColor,
    this.onTap,
  });

  final IconData icon;
  final ZTone tone;
  final String title;
  final String sub;
  final Widget trailing;
  final Color? titleColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          ZIconTile(icon: icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Z.text(13.5, w: FontWeight.w800).copyWith(color: titleColor),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );

   return onTap == null
    ? content
    : GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      );
  }
}

class SettingsValue extends StatelessWidget {
  const SettingsValue(this.value, {super.key});
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 96),
          child: Text(
            value,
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
  }
}

Future<void> showVideoQualitySheet(
  BuildContext context, {
  required VideoQuality current,
  required ValueChanged<VideoQuality> onSelected,
}) {
  return showCupertinoModalPopup<void>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: const Text('Video Quality'),
      message: const Text('Default resolution for uploaded clips'),
      actions: [
        for (final quality in VideoQuality.values)
          CupertinoActionSheetAction(
            isDefaultAction: quality == current,
            onPressed: () {
              Navigator.pop(ctx);
              onSelected(quality);
            },
            child: Text(
              quality == current ? '${quality.label} ✓' : quality.label,
            ),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Cancel'),
      ),
    ),
  );
}

Future<void> showConnectedAccountsSheet(
  BuildContext context, {
  required List<LinkedProviderInfo> providers,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Z.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Connected Accounts', style: Z.display(22)),
            const SizedBox(height: 14),
            if (providers.isEmpty)
              Text(
                'Ulangan provayderlar topilmadi.',
                style: Z.text(13, w: FontWeight.w600, color: Z.ink2),
              )
            else
              for (final p in providers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ZBlock(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Icon(p.icon, size: 22, color: Z.ink),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            p.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Z.text(13, w: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showBlockedUsersSheet(
  BuildContext context, {
  required List<BlockedUser> users,
  required ValueChanged<String> onUnblock,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Z.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Blocked Users', style: Z.display(22)),
            const SizedBox(height: 14),
            if (users.isEmpty)
              Text(
                'Bloklangan foydalanuvchilar yo‘q.',
                style: Z.text(13, w: FontWeight.w600, color: Z.ink2),
              )
            else
              for (final u in users)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ZBlock(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.name, style: Z.text(13.5, w: FontWeight.w800)),
                              Text(u.handle, style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2)),
                            ],
                          ),
                        ),
                        CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          onPressed: () {
                            onUnblock(u.id);
                            Navigator.pop(ctx);
                          },
                          child: Text(
                            'Unblock',
                            style: Z.text(12.5, w: FontWeight.w800, color: Z.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    ),
  );
}