import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

enum AttachSource { camera, gallery, files }

Future<AttachSource?> showAttachSourceSheet(BuildContext context) {
  final l10n = context.l10n;
  return showModalBottomSheet<AttachSource>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    constraints: ZLayout.sheetConstraints(context),
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ZBlock(
            radius: 28,
            lip: 4,
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Z.ink3.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.attachFileTitle,
                  style: Z.display(20),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.attachFileSub,
                  style: Z.text(12.5, color: Z.ink2),
                ),
                const SizedBox(height: 14),
                ZBlock(
                  radius: 22,
                  lip: 2,
                  child: Column(
                    children: [
                      _AttachOptionTile(
                        icon: Icons.camera_alt_outlined,
                        tone: ZTone.primary,
                        title: l10n.openCameraTitle,
                        subtitle: l10n.openCameraSub,
                        onTap: () => Navigator.pop(context, AttachSource.camera),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: ZDash(),
                      ),
                      _AttachOptionTile(
                        icon: Icons.photo_library_outlined,
                        tone: ZTone.secondary,
                        title: l10n.openGalleryTitle,
                        subtitle: l10n.openGallerySub,
                        onTap: () =>
                            Navigator.pop(context, AttachSource.gallery),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: ZDash(),
                      ),
                      _AttachOptionTile(
                        icon: Icons.insert_drive_file_outlined,
                        tone: ZTone.tertiary,
                        title: l10n.openFilesTitle,
                        subtitle: l10n.openFilesSub,
                        onTap: () => Navigator.pop(context, AttachSource.files),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ZButton(
                  label: l10n.cancel,
                  small: true,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _AttachOptionTile extends StatefulWidget {
  const _AttachOptionTile({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final ZTone tone;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_AttachOptionTile> createState() => _AttachOptionTileState();
}

class _AttachOptionTileState extends State<_AttachOptionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        color: _pressed ? Z.surface2 : Z.surface,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            ZIconTile(icon: widget.icon, tone: widget.tone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: Z.text(14, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle,
                    style: Z.text(11.5, color: Z.ink2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}