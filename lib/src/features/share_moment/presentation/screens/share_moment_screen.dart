import 'package:appwrite/appwrite.dart' show AppwriteException;
import 'package:cached_network_image/cached_network_image.dart';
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
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/share_moment/presentation/widgets/music_picker_sheet.dart';
import 'package:share_moment/widgets/attachSourcetSheet.dart';
import 'package:share_moment/widgets/music_wave.dart';
import 'package:share_moment/widgets/shimmer_box.dart';

import '../../../../../widgets/zest_widgets.dart';
import 'watermark_screen.dart';

class ShareMomentScreen extends StatefulWidget {
  const ShareMomentScreen({super.key, this.editing});

  /// Если передан — экран открывается в режиме редактирования существующего
  /// поста автора: поля предзаполняются, а публикация заменяется обновлением.
  final MomentPost? editing;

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

  static const int _maxTags = 10;

  /// Быстрые подсказки хештегов — добавляются одним тапом.
  static const List<String> _suggestedTags = [
    'travel',
    'sunset',
    'nature',
    'behindthescenes',
    'food',
    'ootd',
    'music',
    'photography',
  ];

  final ImagePicker _picker = ImagePicker();
  final List<_Attachment> _attachments = [];
  final TextEditingController _caption = TextEditingController();
  final TextEditingController _tagInput = TextEditingController();
  final List<String> _tags = [];

  MomentVisibility _selectedVisibility = MomentVisibility.public;
  MomentMusic? _music;
  bool _picking = false;
  bool _publishing = false;

  /// URL уже загруженного фото — при редактировании до замены пользователем.
  String? _remoteImageUrl;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final post = widget.editing;
    if (post != null) {
      _caption.text = post.description;
      _tags.addAll(post.tags);
      _selectedVisibility = post.visibility;
      _music = post.music;
      _remoteImageUrl = post.fileUrl.isEmpty ? null : post.fileUrl;
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    _tagInput.dispose();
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

  // ---- Music --------------------------------------------------------------

  Future<void> _openMusicPicker() async {
    final result = await showMusicPicker(context, current: _music);
    if (result == null || !mounted) return;
    setState(() => _music = result.music);
  }

  // ---- Hashtags -----------------------------------------------------------

  /// Разбирает ввод (пробелы/запятые → несколько тегов), чистит и добавляет
  /// новые хештеги, пропуская дубликаты и соблюдая лимит.
  void _commitTags() {
    final raw = _tagInput.text;
    final added = <String>[];
    for (final part in raw.split(RegExp(r'[\s,]+'))) {
      final tag = MomentPost.sanitizeTag(part);
      if (tag.isEmpty) continue;
      final exists =
          _tags.any((t) => t.toLowerCase() == tag.toLowerCase()) ||
          added.any((t) => t.toLowerCase() == tag.toLowerCase());
      if (exists) continue;
      if (_tags.length + added.length >= _maxTags) {
        _showMessage('Можно добавить не больше $_maxTags хештегов');
        break;
      }
      added.add(tag);
    }
    if (added.isEmpty) return;
    setState(() {
      _tags.addAll(added);
      _tagInput.clear();
    });
  }

  void _removeTag(String tag) {
    setState(() => _tags.remove(tag));
  }

  /// Добавляет один хештег напрямую (например, из подсказок). Пропускает
  /// пустые значения, дубликаты и соблюдает лимит.
  void _addTag(String raw) {
    final tag = MomentPost.sanitizeTag(raw);
    if (tag.isEmpty) return;
    if (_tags.any((t) => t.toLowerCase() == tag.toLowerCase())) return;
    if (_tags.length >= _maxTags) {
      _showMessage('Можно добавить не больше $_maxTags хештегов');
      return;
    }
    setState(() => _tags.add(tag));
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
    final hasRemoteImage = _remoteImageUrl != null && _remoteImageUrl!.isNotEmpty;
    if (images.isEmpty && !hasRemoteImage) {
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
      // Загружаем новое фото, только если пользователь его выбрал или заменил.
      String? uploadedFileUrl;
      if (images.isNotEmpty) {
        final first = images.first;
        final bytes = await first.file.readAsBytes();
        final stored = await repository.uploadPhoto(
          bytes: bytes,
          filename: first.name,
          contentType: first.file.mimeType,
        );
        uploadedFileId = stored.id;
        uploadedFileUrl = stored.url;
      }
      final fileUrl = uploadedFileUrl ?? _remoteImageUrl ?? '';

      if (_isEditing) {
        final post = widget.editing!;
        await repository.updateMomentPost(
          uid: uid,
          postId: post.id,
          authorName: authorName,
          fileUrl: fileUrl,
          description: _caption.text.trim(),
          visibility: _selectedVisibility,
          music: _music,
          tags: List<String>.unmodifiable(_tags),
        );
        // Фото заменили — удаляем прежний файл из хранилища.
        if (uploadedFileUrl != null &&
            post.fileUrl.isNotEmpty &&
            post.fileUrl != uploadedFileUrl) {
          await repository.deletePhotoByUrl(post.fileUrl);
        }
      } else {
        await repository.createMomentPost(
          uid: uid,
          authorName: authorName,
          fileUrl: fileUrl,
          description: _caption.text.trim(),
          visibility: _selectedVisibility,
          music: _music,
          tags: List<String>.unmodifiable(_tags),
        );
      }
      if (!mounted) return;
      _showMessage(_isEditing ? 'Момент обновлён' : 'Момент опубликован');
      Navigator.of(context).maybePop(true);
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
    final images = _attachments.where((a) => a.isImage).toList();
    final cover = images.isEmpty ? null : images.first;

    return Scaffold(
      backgroundColor: Z.bg,
      body: ZPage(
        children: [
          ZHeader(
            title: _isEditing ? 'Edit Moment' : 'Share Moment',
            showBack: true,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _PreviewCard(
                  attachment: cover,
                  remoteUrl: _remoteImageUrl,
                  music: _music,
                  picking: _picking,
                  onPickPhoto: _onAttachTap,
                  onOpenMusic: _openMusicPicker,
                  onRemoveMusic: () => setState(() => _music = null),
                ),
                if (images.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _PhotoStrip(
                    photos: images,
                    picking: _picking,
                    onAdd: _onAttachTap,
                    onRemove: _removeAttachment,
                  ),
                ],

                const SizedBox(height: 16),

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
                      _HashtagEditor(
                        controller: _tagInput,
                        tags: _tags,
                        suggestions: _suggestedTags,
                        onAdd: _commitTags,
                        onRemove: _removeTag,
                        onSuggestion: _addTag,
                      ),
                      const SizedBox(height: 16),
                      const ZDash(),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(
                            'Audience',
                            style: Z.text(12.5, w: FontWeight.w800),
                          ),
                          const Spacer(),
                          Icon(
                            isPrivate
                                ? Icons.lock_rounded
                                : Icons.public_rounded,
                            size: 13,
                            color: Z.ink3,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isPrivate ? 'Only followers' : 'Everyone',
                            style: Z.text(
                              11.5,
                              w: FontWeight.w700,
                              color: Z.ink3,
                            ),
                          ),
                        ],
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
                  child: _ActionRow(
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
                ),

                const SizedBox(height: 20),

                IgnorePointer(
                  ignoring: _publishing,
                  child: Opacity(
                    opacity: _publishing ? 0.65 : 1,
                    child: ZButton(
                      label: _publishing
                          ? (_isEditing ? 'Saving...' : 'Publishing...')
                          : (_isEditing ? 'Save Changes' : 'Publish Now'),
                      trailingIcon: _isEditing
                          ? Icons.check_rounded
                          : Icons.arrow_forward,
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
            Icon(icon, size: 19, color: selected ? Z.onPrimarySoft : Z.ink2),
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

/// Ввод хештегов: поле + «+», ниже — плавно появляющиеся чипы и быстрые
/// подсказки, которые добавляются одним тапом.
class _HashtagEditor extends StatelessWidget {
  const _HashtagEditor({
    required this.controller,
    required this.tags,
    required this.suggestions,
    required this.onAdd,
    required this.onRemove,
    required this.onSuggestion,
  });

  final TextEditingController controller;
  final List<String> tags;
  final List<String> suggestions;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    final lowerTags = tags.map((t) => t.toLowerCase()).toList();
    final visibleSuggestions = suggestions
        .where((s) => !lowerTags.contains(s.toLowerCase()))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ZField(
          label: 'Hashtags',
          hint: 'travel sunset behindthescenes',
          icon: Icons.tag_rounded,
          controller: controller,
          trailing: Icons.add_rounded,
          onTrailingTap: onAdd,
          onSubmitted: (_) => onAdd(),
          textInputAction: TextInputAction.done,
          helper: tags.isEmpty
              ? 'Добавьте теги — по ним ваш момент найдут в Explore'
              : null,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: tags.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tag in tags)
                        _TagChip(
                          key: ValueKey(tag),
                          tag: tag,
                          onRemove: () => onRemove(tag),
                        ),
                    ],
                  ),
                ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: visibleSuggestions.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Популярные',
                        style: Z.text(
                          11,
                          w: FontWeight.w800,
                          color: Z.ink3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in visibleSuggestions)
                            _SuggestionChip(
                              key: ValueKey('suggest-$tag'),
                              tag: tag,
                              onTap: () => onSuggestion(tag),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// Подсказка-хештег: пунктирный чип, который добавляется по тапу.
class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({super.key, required this.tag, required this.onTap});

  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 6 * (1 - t)), child: child),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
          decoration: BoxDecoration(
            color: Z.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Z.line, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_rounded, size: 13, color: Z.primary),
              const SizedBox(width: 4),
              Text(
                '#$tag',
                style: Z.text(12, w: FontWeight.w700, color: Z.ink2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Чип одного хештега с анимацией появления и кнопкой удаления.
class _TagChip extends StatelessWidget {
  const _TagChip({super.key, required this.tag, required this.onRemove});

  final String tag;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.6 + 0.4 * t,
          alignment: Alignment.center,
          child: child,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
        decoration: BoxDecoration(
          color: Z.primarySoft,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Z.ink, width: 1.5),
          boxShadow: const [
            BoxShadow(color: Z.ink, offset: Offset(0, 2), blurRadius: 0),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '#$tag',
              style: Z.text(12.5, w: FontWeight.w800, color: Z.onPrimarySoft),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: const Icon(
                Icons.close_rounded,
                size: 14,
                color: Z.onPrimarySoft,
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

// ---- Preview --------------------------------------------------------------

/// Крупное превью публикуемого фото с «музыкальным стикером» снизу.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.attachment,
    required this.remoteUrl,
    required this.music,
    required this.picking,
    required this.onPickPhoto,
    required this.onOpenMusic,
    required this.onRemoveMusic,
  });

  final _Attachment? attachment;

  /// URL уже загруженного фото (режим редактирования) — показывается, если
  /// пользователь ещё не выбрал новое.
  final String? remoteUrl;
  final MomentMusic? music;
  final bool picking;
  final VoidCallback onPickPhoto;
  final VoidCallback onOpenMusic;
  final VoidCallback onRemoveMusic;

  @override
  Widget build(BuildContext context) {
    final thumb = attachment?.thumb;
    final hasRemote = thumb == null && remoteUrl != null && remoteUrl!.isNotEmpty;
    final hasImage = thumb != null || hasRemote;

    return ZBlock(
      radius: 30,
      lip: 4,
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (thumb != null)
              Image.memory(
                thumb,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    _EmptyPreview(picking: false, onPick: onPickPhoto),
              )
            else if (hasRemote)
              CachedNetworkImage(
                imageUrl: remoteUrl!,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ShimmerBox(radius: 0),
                errorWidget: (_, _, _) =>
                    _EmptyPreview(picking: false, onPick: onPickPhoto),
              )
            else
              _EmptyPreview(picking: picking, onPick: onPickPhoto),
            if (hasImage)
              Positioned(
                top: 12,
                right: 12,
                child: _GlassPill(
                  onTap: picking ? null : onPickPhoto,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.swap_horiz_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Change',
                        style: Z.text(
                          11.5,
                          w: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: _MusicSticker(
                music: music,
                onAdd: onOpenMusic,
                onRemove: onRemoveMusic,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyPreview extends StatelessWidget {
  const _EmptyPreview({required this.picking, required this.onPick});

  final bool picking;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: picking ? null : onPick,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: Z.artGradient(0)),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 76),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    color: Z.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: Z.ink, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Z.ink,
                        offset: Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: picking
                      ? const Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Z.primary,
                            ),
                          ),
                        )
                      : const Icon(
                          Icons.add_a_photo_rounded,
                          size: 30,
                          color: Z.ink,
                        ),
                ),
                const SizedBox(height: 14),
                Text('Добавьте фото', style: Z.display(20)),
                const SizedBox(height: 6),
                Text(
                  'Нажмите, чтобы выбрать из галереи, камеры или файлов',
                  textAlign: TextAlign.center,
                  style: Z.text(12, color: Z.ink2, height: 1.35),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Полупрозрачная «стеклянная» таблетка поверх фото.
class _GlassPill extends StatelessWidget {
  const _GlassPill({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.2,
        ),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}

/// Стикер музыки: либо выбранный трек, либо приглашение добавить (опционально).
class _MusicSticker extends StatelessWidget {
  const _MusicSticker({
    required this.music,
    required this.onAdd,
    required this.onRemove,
  });

  final MomentMusic? music;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: music == null ? _add() : _selected(music!),
    );
  }

  Widget _add() {
    return _GlassPill(
      key: const ValueKey('add-music'),
      onTap: onAdd,
      child: Row(
        children: [
          const Icon(Icons.music_note_rounded, size: 18, color: Colors.white),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Добавить музыку',
              style: Z.text(13, w: FontWeight.w800, color: Colors.white),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              'Optional',
              style: Z.text(9.5, w: FontWeight.w800, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _selected(MomentMusic music) {
    return _GlassPill(
      key: ValueKey('music-${music.id}'),
      onTap: onAdd,
      padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
      child: Row(
        children: [
          _CoverThumb(music: music, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        music.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Z.text(
                          13,
                          w: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    const MusicWave(color: Colors.white, size: 13),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  music.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(11, w: FontWeight.w600, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRemove,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverThumb extends StatelessWidget {
  const _CoverThumb({required this.music, this.size = 36});

  final MomentMusic music;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cover = music.coverUrl;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Z.surface2,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: cover != null && cover.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: cover,
              fit: BoxFit.cover,
              placeholder: (_, _) => const ShimmerBox(radius: 0),
              errorWidget: (_, _, _) => const _MusicThumbFallback(),
            )
          : const _MusicThumbFallback(),
    );
  }
}

class _MusicThumbFallback extends StatelessWidget {
  const _MusicThumbFallback();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: Z.artGradient(3)),
      child: const Center(
        child: Icon(Icons.music_note_rounded, size: 18, color: Z.artInk),
      ),
    );
  }
}

/// Горизонтальная лента загруженных фото с кнопкой добавления.
class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.photos,
    required this.picking,
    required this.onAdd,
    required this.onRemove,
  });

  final List<_Attachment> photos;
  final bool picking;
  final VoidCallback onAdd;
  final void Function(_Attachment) onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 66,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: photos.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          if (i == photos.length) {
            return _AddTile(picking: picking, onTap: onAdd);
          }
          return _ThumbTile(
            attachment: photos[i],
            onRemove: () => onRemove(photos[i]),
          );
        },
      ),
    );
  }
}

class _ThumbTile extends StatelessWidget {
  const _ThumbTile({required this.attachment, required this.onRemove});

  final _Attachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final thumb = attachment.thumb;
    return SizedBox(
      width: 66,
      height: 66,
      child: Stack(
        children: [
          Positioned.fill(
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Z.surface2,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Z.ink, width: 2),
              ),
              child: thumb != null
                  ? Image.memory(
                      thumb,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : const Icon(Icons.image_outlined, color: Z.artInk),
            ),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Z.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: Z.surface, width: 1.5),
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.picking, required this.onTap});

  final bool picking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: picking ? null : onTap,
      child: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: Z.primarySoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Z.ink, width: 2),
        ),
        child: picking
            ? const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Z.onPrimarySoft,
                  ),
                ),
              )
            : const Icon(Icons.add_rounded, size: 28, color: Z.onPrimarySoft),
      ),
    );
  }
}
