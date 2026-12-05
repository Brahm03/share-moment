import 'package:file_picker/file_picker.dart';
import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/curse_words_check.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/widgets/attachSourcetSheet.dart';
import 'package:flutter/material.dart';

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

  String _selectedMode = 'public';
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
    // На iOS галерея требует доступ к медиатеке. На Android image_picker
    // использует системный Photo Picker, которому разрешения не нужны.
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

  /// Валидирует размер, готовит превью и добавляет выбранные файлы в список.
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

  /// Публикует первый выбранный файл: фото уходит в Appwrite Storage,
  /// метаданные — в Firebase Firestore (`overall` + `users/{uid}/moments`).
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
      );
      if (!mounted) return;
      _showMessage('Момент опубликован');
      Navigator.of(context).maybePop();
    } on AppwriteException catch (e) {
      if (uploadedFileId != null) {
        try {
          await repository.deleteUploadedFile(uploadedFileId);
        } catch (_) {
          // The original Appwrite error is more useful to show.
        }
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
        } catch (_) {
          // The original Firestore error is more useful to show.
        }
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
        } catch (_) {
          // Preserve the original publication error.
        }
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
                ZField(
                  label: 'Caption',
                  hint: 'Golden hour filming behind the scenes on set today...',
                  maxLines: 4,
                  helper: 'Add context for your followers',
                  controller: _caption,
                ),
                const SizedBox(height: 16),
                // const ZField(
                //   label: 'Audience',
                //   hint: 'Everyone',
                //   trailing: Icons.expand_more,
                //   helper: 'Control who can see this upload',
                // ),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: ZSelectField(
                        hint: 'Public',
                        value: '',
                        icon: Icons.public,
                        // trailing: Icons.keyboard_arrow_down_rounded,
                        // Если выбран Public — цветная рамка, иначе — нейтральная/бесцветная
                        borderColor: _selectedMode == 'public'
                            ? Colors.blue
                            : Colors.black, // или Z.ink3.withOpacity(0.25)
                        pressedBorderColor: Colors.blue,
                        onTap: () {
                          setState(() {
                            _selectedMode = 'public';
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: ZSelectField(
                        hint: 'Private',
                        value: '',
                        icon: Icons.privacy_tip,
                        // trailing: Icons.keyboard_arrow_down_rounded,
                        // Если выбран Private — цветная рамка, иначе — другой/нейтральный цвет
                        borderColor: _selectedMode == 'private'
                            ? Colors.blue
                            : Colors.black, // или Z.ink3.withOpacity(0.25)
                        pressedBorderColor: Colors.blue,
                        onTap: () {
                          setState(() {
                            _selectedMode = 'private';
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    ZButton(
                      onTap: _onAttachTap,
                      label: 'Attach file',
                      icon: Icons.upload_outlined,
                      small: true,
                      block: false,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Max 10MB',
                      style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                    ),
                  ],
                ),
                if (_attachments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final attachment in _attachments)
                    _AttachmentTile(
                      attachment: attachment,
                      onRemove: () => _removeAttachment(attachment),
                    ),
                ],
                const SizedBox(height: 16),
                ZButton(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const WatermarkScreen()),
                  ),
                  label: 'Фото со штампом',
                  icon: Icons.branding_watermark_outlined,
                  small: true,
                  block: false,
                ),
                const SizedBox(height: 24),
                ZButton(
                  label: _publishing ? 'Publishing...' : 'Publish Now',
                  trailingIcon: Icons.arrow_forward,
                  tone: ZTone.primary,
                  onTap: _publishing ? null : _publish,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Выбранный пользователем файл/фото, отображаемый в интерфейсе.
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

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({required this.attachment, required this.onRemove});

  final _Attachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ZBlock(
        radius: 18,
        lip: 2,
        padding: const EdgeInsets.all(10),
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
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Z.surface2,
                  shape: BoxShape.circle,
                  border: Border.all(color: Z.ink, width: 1.5),
                ),
                child: const Icon(Icons.close_rounded, size: 17, color: Z.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbnail() {
    const double size = 52;
    final radius = BorderRadius.circular(14);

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
      child: Icon(_iconFor(attachment.name), size: 24, color: Z.onPrimarySoft),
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
