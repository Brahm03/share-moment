import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/curse_words_check.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/widgets/attachSourcetSheet.dart';

import '../../../../../widgets/zest_widgets.dart';
import 'watermark_screen.dart';

class ShareMomentScreen extends StatefulWidget {
  const ShareMomentScreen({super.key});

  @override
  State<ShareMomentScreen> createState() => _ShareMomentScreenState();
}

class _ShareMomentScreenState extends State<ShareMomentScreen> {
  static const int _maxBytes = 10 * 1024 * 1024; // 10 MB
  static const Set<String> _imageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'gif',
    'webp',
    'bmp',
    'heic',
    'heif',
    'tif',
    'tiff',
  };

  final ImagePicker _picker = ImagePicker();
  final List<_Attachment> _attachments = [];
  final TextEditingController _caption = TextEditingController();

  MomentVisibility _selectedVisibility = MomentVisibility.public;
  bool _picking = false;
  bool _publishing = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  // ---- Picking ------------------------------------------------------------

  Future<void> _onAttachTap() async {
    if (_picking) return;
    final source = await showAttachSourceSheet(context);
    if (source == null || !mounted) return;

    setState(() => _picking = true);
    try {
      switch (source) {
        case AttachSource.camera:
          await _pickFromCamera();
        case AttachSource.gallery:
          await _pickFromGallery();
        case AttachSource.files:
          await _pickFromFiles();
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickFromCamera() async {
    if (!await _ensurePermission(Permission.camera, 'камере')) return;
    try {
      final XFile? shot = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 88,
      );
      if (shot == null) return;
      await _appendFiles([shot]);
    } on PlatformException catch (e) {
      _showMessage('Не удалось открыть камеру: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Не удалось сделать фото: $e');
    }
  }

  Future<void> _pickFromGallery() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (!await _ensurePermission(Permission.photos, 'галерее')) return;
    }
    try {
      final List<XFile> picked = await _picker.pickMultiImage(imageQuality: 88);
      await _appendFiles(picked);
    } on PlatformException catch (e) {
      _showMessage('Не удалось открыть галерею: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Не удалось выбрать файл: $e');
    }
  }

  Future<void> _pickFromFiles() async {
    try {
      final List<PlatformFile> picked = await FilePicker.pickFiles(
        type: FileType.any,
      );
      await _appendFiles(picked.map((f) => f.xFile).toList());
    } on PlatformException catch (e) {
      _showMessage('Не удалось открыть файлы: ${e.message ?? e.code}');
    } catch (e) {
      _showMessage('Не удалось выбрать файл: $e');
    }
  }

  Future<void> _appendFiles(List<XFile> files) async {
    if (files.isEmpty) return;

    final accepted = <_Attachment>[];
    final rejected = <String>[];
    for (final file in files) {
      try {
        final size = await file.length();
        if (size > _maxBytes) {
          rejected.add(file.name);
          continue;
        }
        final isImage = _isImageFile(file);
        accepted.add(
          _Attachment(
            file: file,
            name: file.name,
            sizeBytes: size,
            isImage: isImage,
            thumb: isImage ? await file.readAsBytes() : null,
          ),
        );
      } catch (_) {
        rejected.add(file.name);
      }
    }

    if (!mounted) return;
    if (accepted.isNotEmpty) {
      setState(() => _attachments.addAll(accepted));
    }
    if (rejected.isNotEmpty) {
      _showMessage('Файлы больше 10 МБ не добавлены: ${rejected.join(', ')}');
    }
  }

  void _removeAttachment(_Attachment attachment) {
    setState(() => _attachments.remove(attachment));
  }

  // ---- Publishing ---------------------------------------------------------

  Future<void> _publish() async {
    if (_publishing) return;

    final hasBadWord = ProfanityFilter.hasBadWords(_caption.text.trim());

    if (hasBadWord) {
      _showMessage(
        "Can not include these words in your caption ${ProfanityFilter.findBadWords(_caption.text.trim())}",
      );
      return;
    }

    final images = _attachments.where((a) => a.isImage).toList();
    if (images.isEmpty) {
      _showMessage('Добавьте фото для публикации');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('Нужно войти в аккаунт');
      return;
    }
    final uid = user.uid;
    final authorName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : user.email?.split('@').first ?? 'Creator';

    setState(() => _publishing = true);
    final repository = context.read<MomentRepository>();
    String? uploadedFileId;
    try {
      final first = images.first;
      final bytes = await first.file.readAsBytes();
      final stored = await repository.uploadPhoto(
        bytes: bytes,
        filename: first.name,
        contentType: first.file.mimeType,
      );
      uploadedFileId = stored.id;
      await repository.createMomentPost(
        uid: uid,
        authorName: authorName,
        fileUrl: stored.url,
        description: _caption.text.trim(),
        visibility: _selectedVisibility,
      );
      if (!mounted) return;
      _showMessage('Момент опубликован');
      Navigator.of(context).maybePop();
    } on AppwriteException catch (e) {
      if (uploadedFileId != null) {
        try {
          await repository.deleteUploadedFile(uploadedFileId);
        } catch (_) {}
      }
      if (mounted) {
        final message = switch (e.type) {
          'storage_bucket_not_found' =>
            'Appwrite bucket не найден. Проверьте его ID в Appwrite Console.',
          'user_unauthorized' =>
            'Нет права загрузки: Appwrite Console → Storage → Moments → '
                'Security → Permissions → Create → Any.',
          _ =>
            'Ошибка Appwrite (${e.type ?? e.code ?? 'unknown'}): '
                '${e.message ?? 'не удалось загрузить фото'}',
        };
        _showMessage(message);
      }
    } on FirebaseException catch (e) {
      if (uploadedFileId != null) {
        try {
          await repository.deleteUploadedFile(uploadedFileId);
        } catch (_) {}
      }
      if (mounted) {
        final message = e.code == 'permission-denied'
            ? 'Firestore запретил операцию. Примените правила командой '
                  'firebase deploy --only firestore:rules.'
            : 'Ошибка Firebase (${e.code}): ${e.message ?? 'неизвестная ошибка'}';
        _showMessage(message);
      }
    } catch (e) {
      if (uploadedFileId != null) {
        try {
          await repository.deleteUploadedFile(uploadedFileId);
        } catch (_) {}
      }
      if (mounted) {
        _showMessage('Не удалось опубликовать: $e');
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  bool _isImageFile(XFile file) {
    final mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return true;
    final dot = file.name.lastIndexOf('.');
    if (dot == -1 || dot == file.name.length - 1) return false;
    return _imageExtensions.contains(
      file.name.substring(dot + 1).toLowerCase(),
    );
  }

  // ---- Permissions --------------------------------------------------------

  Future<bool> _ensurePermission(Permission permission, String label) async {
    if (kIsWeb) return true;

    var status = await permission.status;
    if (status.isGranted || status.isLimited) return true;

    if (status.isPermanentlyDenied) {
      await _showPermissionDialog(label);
      return false;
    }

    status = await permission.request();
    if (status.isGranted || status.isLimited) return true;

    if (status.isPermanentlyDenied) {
      await _showPermissionDialog(label);
    } else {
      _showMessage('Доступ к $label не предоставлен');
    }
    return false;
  }

  Future<void> _showPermissionDialog(String label) async {
    if (!mounted) return;
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Z.ink, width: 2),
        ),
        title: Text(
          'Нужен доступ к $label',
          style: Z.text(16, w: FontWeight.w800),
        ),
        content: Text(
          'Разрешите доступ в настройках приложения, чтобы продолжить.',
          style: Z.text(13.5, color: Z.ink2, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Отмена',
              style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Настройки',
              style: Z.text(13.5, w: FontWeight.w800, color: Z.primary),
            ),
          ),
        ],
      ),
    );
    if (openSettings == true) await openAppSettings();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Z.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: Text(
            message,
            style: Z.text(13, w: FontWeight.w600, color: Z.onPrimary),
          ),
        ),
      );
  }

  // ---- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isPrivate = _selectedVisibility == MomentVisibility.private;

    return Scaffold(
      backgroundColor: Z.bg,
      body: ZPage(
        children: [
          const ZHeader(
            title: 'Share Moment',
            showBack: true,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZBlock(
                  radius: 26,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ZField(
                        label: 'Caption',
                        hint: 'Golden hour filming behind the scenes on set today...',
                        maxLines: 4,
                        helper: 'Add context for your followers',
                        controller: _caption,
                      ),
                      const SizedBox(height: 16),
                      const ZDash(),
                      const SizedBox(height: 14),
                      Text(
                        'Audience',
                        style: Z.text(12.5, w: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _AudienceOption(
                              icon: Icons.public_rounded,
                              label: 'Public',
                              subtitle: 'Everyone',
                              selected: !isPrivate,
                              onTap: () => setState(
                                () => _selectedVisibility =
                                    MomentVisibility.public,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _AudienceOption(
                              icon: Icons.lock_outline_rounded,
                              label: 'Private',
                              subtitle: 'Followers & Following',
                              selected: isPrivate,
                              onTap: () => setState(
                                () => _selectedVisibility =
                                    MomentVisibility.private,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                ZBlock(
                  radius: 26,
                  child: Column(
                    children: [
                      _ActionRow(
                        icon: Icons.upload_outlined,
                        tone: ZTone.primary,
                        title: 'Attach file',
                        subtitle: _attachments.isEmpty
                            ? 'Photo or file · Max 10MB'
                            : '${_attachments.length} selected · Max 10MB',
                        trailing: _picking
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Z.primary,
                                ),
                              )
                            : const ZChevron(),
                        onTap: _onAttachTap,
                      ),
                      if (_attachments.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: ZDash(),
                        ),
                        for (int i = 0; i < _attachments.length; i++) ...[
                          if (i > 0)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: ZDash(),
                            ),
                          _AttachmentRow(
                            attachment: _attachments[i],
                            onRemove: () => _removeAttachment(_attachments[i]),
                          ),
                        ],
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: ZDash(),
                      ),
                      _ActionRow(
                        icon: Icons.branding_watermark_outlined,
                        tone: ZTone.secondary,
                        title: 'Фото со штампом',
                        subtitle: 'Добавить дату, устройство и текст',
                        trailing: const ZChevron(),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const WatermarkScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                IgnorePointer(
                  ignoring: _publishing,
                  child: Opacity(
                    opacity: _publishing ? 0.65 : 1,
                    child: ZButton(
                      label: _publishing ? 'Publishing...' : 'Publish Now',
                      trailingIcon: Icons.arrow_forward,
                      tone: ZTone.primary,
                      onTap: _publishing ? null : _publish,
                    ),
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

class _AudienceOption extends StatelessWidget {
  const _AudienceOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? Z.primarySoft : Z.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Z.ink : Z.line,
            width: selected ? 2 : 1.5,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(color: Z.ink, offset: Offset(0, 2), blurRadius: 0),
                ]
              : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? Z.onPrimarySoft : Z.ink2,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(
                      13.5,
                      w: FontWeight.w800,
                      color: selected ? Z.ink : Z.ink2,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(
                      11,
                      w: FontWeight.w600,
                      color: selected ? Z.onPrimarySoft : Z.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.tone,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final ZTone tone;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            ZIconTile(icon: icon, tone: tone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Z.text(14.5, w: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Z.text(12, color: Z.ink2)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _Attachment {
  const _Attachment({
    required this.file,
    required this.name,
    required this.sizeBytes,
    required this.isImage,
    this.thumb,
  });

  final XFile file;
  final String name;
  final int sizeBytes;
  final bool isImage;
  final Uint8List? thumb;
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.attachment, required this.onRemove});

  final _Attachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          _thumbnail(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  attachment.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(13.5, w: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatSize(attachment.sizeBytes),
                  style: Z.text(11.5, color: Z.ink3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRemove,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Z.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: Z.ink, width: 1.5),
              ),
              child: const Icon(Icons.close_rounded, size: 16, color: Z.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumbnail() {
    const double size = 46;
    final radius = BorderRadius.circular(12);

    if (attachment.isImage && attachment.thumb != null) {
      return Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Z.surface2,
          borderRadius: radius,
          border: Border.all(color: Z.ink, width: 1.5),
        ),
        child: Image.memory(
          attachment.thumb!,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.broken_image_outlined, color: Z.artInk),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.primarySoft,
        borderRadius: radius,
        border: Border.all(color: Z.ink, width: 1.5),
      ),
      child: Icon(_iconFor(attachment.name), size: 22, color: Z.onPrimarySoft),
    );
  }

  static IconData _iconFor(String name) {
    final dot = name.lastIndexOf('.');
    final ext = dot == -1 ? '' : name.substring(dot + 1).toLowerCase();
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      case 'doc':
      case 'docx':
      case 'txt':
      case 'rtf':
        return Icons.description_outlined;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return Icons.table_chart_outlined;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow_outlined;
      case 'zip':
      case 'rar':
      case '7z':
      case 'tar':
      case 'gz':
        return Icons.folder_zip_outlined;
      case 'mp4':
      case 'mov':
      case 'avi':
      case 'mkv':
      case 'webm':
        return Icons.movie_outlined;
      case 'mp3':
      case 'wav':
      case 'm4a':
      case 'aac':
      case 'flac':
        return Icons.audiotrack_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  static String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes Б';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} КБ';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} МБ';
  }
} 