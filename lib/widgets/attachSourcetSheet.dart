import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

enum AttachSource { camera, gallery, files }

Future<AttachSource?> showAttachSourceSheet(BuildContext context) {
  return showModalBottomSheet<AttachSource>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) {
      return SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Z.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Z.ink, width: 2),
          ),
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
                'Прикрепить файл',
                style: Z.text(17, w: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Выберите источник загрузки',
                style: Z.text(12.5, color: Z.ink3),
              ),
              const SizedBox(height: 16),
              _AttachOptionTile(
                icon: Icons.camera_alt_outlined,
                title: 'Открыть камеру',
                subtitle: 'Сделать новое фото',
                onTap: () => Navigator.pop(context, AttachSource.camera),
              ),
              const SizedBox(height: 10),
              _AttachOptionTile(
                icon: Icons.photo_library_outlined,
                title: 'Открыть галерею',
                subtitle: 'Выбрать фото или видео из альбомов',
                onTap: () => Navigator.pop(context, AttachSource.gallery),
              ),
              const SizedBox(height: 10),
              _AttachOptionTile(
                icon: Icons.insert_drive_file_outlined,
                title: 'Открыть файлы',
                subtitle: 'Документы, архивы и другие файлы',
                onTap: () => Navigator.pop(context, AttachSource.files),
              ),
              const SizedBox(height: 14),
              ZButton(
                label: 'Отмена',
                small: true,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _AttachOptionTile extends StatefulWidget {
  const _AttachOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _pressed ? Z.surface : Z.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _pressed ? Z.primary : Z.ink,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Z.ink, width: 1.5),
              ),
              child: Icon(widget.icon, size: 20, color: Z.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: Z.text(14, w: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle,
                    style: Z.text(11.5, color: Z.ink3),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: Z.ink2),
          ],
        ),
      ),
    );
  }
}