import 'dart:ui' show ImageFilter;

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
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/service/content_moderation_service.dart';
import 'package:share_moment/src/core/service/imagekit_storage_service.dart';
import 'package:share_moment/src/core/utils/curse_words_check.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/share_moment/presentation/widgets/music_picker_sheet.dart';
import 'package:share_moment/widgets/attachSourcetSheet.dart';
import 'package:share_moment/widgets/music_wave.dart';
import 'package:share_moment/widgets/shimmer_box.dart';

import '../../../../../widgets/zest_widgets.dart';
import 'watermark_screen.dart';

enum _PublishStage { idle, checking, uploading }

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

  /// Максимум фотографий в одном посте (карусель).
  static const int _maxPhotosPerPost = 5;

  static const Duration _aiCooldown = Duration(seconds: 10);
  static final Map<String, DateTime> _lastAiCheckByUid = {};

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

  /// Единый упорядоченный список фото: смесь уже загруженных (remote) и
  /// только что выбранных (local). Первый элемент — обложка.
  final List<_PhotoEntry> _photos = [];
  final PageController _previewController = PageController();
  int _previewIndex = 0;

  final TextEditingController _caption = TextEditingController();
  final TextEditingController _tagInput = TextEditingController();
  final List<String> _tags = [];

  MomentVisibility _selectedVisibility = MomentVisibility.public;
  MomentMusic? _music;
  bool _picking = false;
  _PublishStage _publishStage = _PublishStage.idle;

  bool get _isEditing => widget.editing != null;
  bool get _publishing => _publishStage != _PublishStage.idle;

  @override
  void initState() {
    super.initState();
    final post = widget.editing;
    if (post != null) {
      _caption.text = post.description;
      _tags.addAll(post.tags);
      _selectedVisibility = post.visibility;
      _music = post.music;
      _photos.addAll(_remoteEntriesFrom(post));
    }
  }

  /// Собирает существующие фотографии поста в [ _PhotoEntry.remote ].
  /// Обратная совместимость: у старых постов нет `file_urls` / `file_ids`,
  /// поэтому [MomentPost.photoUrls] и [MomentPost.fileIds] дают одиночную
  /// обложку.
  static List<_PhotoEntry> _remoteEntriesFrom(MomentPost post) {
    final urls = post.photoUrls;
    final ids = post.fileIds;
    final entries = <_PhotoEntry>[];
    for (var i = 0; i < urls.length; i++) {
      final url = urls[i].trim();
      if (url.isEmpty) continue;
      final id = i < ids.length ? ids[i].trim() : '';
      entries.add(_PhotoEntry.remote(remoteUrl: url, remoteFileId: id));
    }
    return entries;
  }

  @override
  void dispose() {
    _caption.dispose();
    _tagInput.dispose();
    _previewController.dispose();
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
      if (shot == null || !mounted) return;
      await _appendFiles([shot]);
    } on PlatformException catch (e) {
      if (mounted) {
        ZSnackBar.error(
          context,
          'Не удалось открыть камеру: ${e.message ?? e.code}',
        );
      }
    } catch (e) {
      if (mounted) {
        ZSnackBar.error(context, 'Не удалось сделать фото: $e');
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (!await _ensurePermission(Permission.photos, 'галерее')) return;
    }
    try {
      final List<XFile> picked = await _picker.pickMultiImage(imageQuality: 88);
      if (!mounted) return;
      await _appendFiles(picked);
    } on PlatformException catch (e) {
      if (mounted) {
        ZSnackBar.error(
          context,
          'Не удалось открыть галерею: ${e.message ?? e.code}',
        );
      }
    } catch (e) {
      if (mounted) {
        ZSnackBar.error(context, 'Не удалось выбрать файл: $e');
      }
    }
  }

  Future<void> _pickFromFiles() async {
    try {
      final List<PlatformFile> picked = await FilePicker.pickFiles(
        type: FileType.any,
      );
      if (!mounted || picked.isEmpty) return;
      await _appendFiles(picked.map((f) => f.xFile).toList());
    } on PlatformException catch (e) {
      if (mounted) {
        ZSnackBar.error(
          context,
          'Не удалось открыть файлы: ${e.message ?? e.code}',
        );
      }
    } catch (e) {
      if (mounted) {
        ZSnackBar.error(context, 'Не удалось выбрать файл: $e');
      }
    }
  }

  Future<void> _appendFiles(List<XFile> files) async {
    if (files.isEmpty) return;

    // Сколько ещё фото можно добавить до лимита карусели.
    final remaining = _maxPhotosPerPost - _photos.length;
    if (remaining <= 0) {
      if (mounted) {
        ZSnackBar.warning(
          context,
          'Можно добавить не больше $_maxPhotosPerPost фото',
        );
      }
      return;
    }

    final accepted = <_Attachment>[];
    final rejected = <String>[];
    var overflow = 0;
    for (final file in files) {
      if (accepted.length >= remaining) {
        overflow++;
        continue;
      }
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
      setState(() {
        _photos.addAll(accepted.map(_PhotoEntry.local));
        if (_photos.length == 1) _previewIndex = 0;
      });
    }

    final warnings = <String>[
      if (rejected.isNotEmpty)
        'Файлы больше 10 МБ не добавлены: ${rejected.join(', ')}',
      if (overflow > 0)
        'Можно добавить не больше $_maxPhotosPerPost фото — '
            'лишние $overflow пропущены',
    ];
    if (warnings.isNotEmpty) {
      ZSnackBar.warning(context, warnings.join('\n'));
    }
  }

  /// Удаляет фото по индексу, безопасно корректируя активную страницу
  /// превью, чтобы не выйти за границы [PageView].
  void _removePhoto(int index) {
    if (index < 0 || index >= _photos.length) return;
    final previousActive = _previewIndex;
    setState(() {
      _photos.removeAt(index);
      if (_photos.isEmpty) {
        _previewIndex = 0;
      } else if (index < previousActive) {
        _previewIndex = previousActive - 1;
      } else {
        _previewIndex = previousActive.clamp(0, _photos.length - 1);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_previewController.hasClients) return;
      if (_previewController.page?.round() != _previewIndex) {
        _previewController.jumpToPage(_previewIndex);
      }
    });
  }

  /// Переключает превью на фото с указанным индексом (тап по превью-ленте).
  void _jumpToPhoto(int index) {
    if (index < 0 || index >= _photos.length) return;
    if (_previewController.hasClients) {
      _previewController.animateToPage(
        index,
        duration: Z.motionFast,
        curve: Z.motionCurve,
      );
    }
    if (_previewIndex != index) {
      setState(() => _previewIndex = index);
    }
  }

  // ---- Music --------------------------------------------------------------

  Future<void> _openMusicPicker() async {
    final result = await showMusicPicker(context, current: _music);
    if (result == null || !mounted) return;
    setState(() => _music = result.music);
  }

  // ---- Hashtags -----------------------------------------------------------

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
        ZSnackBar.warning(context, 'Можно добавить не больше $_maxTags хештегов');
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

  void _addTag(String raw) {
    final tag = MomentPost.sanitizeTag(raw);
    if (tag.isEmpty) return;
    if (_tags.any((t) => t.toLowerCase() == tag.toLowerCase())) return;
    if (_tags.length >= _maxTags) {
      ZSnackBar.warning(context, 'Можно добавить не больше $_maxTags хештегов');
      return;
    }
    setState(() => _tags.add(tag));
  }

  // ---- Publishing ---------------------------------------------------------

  Future<void> _publish() async {
    if (_publishing) return;

    final captionText = _caption.text.trim();
    final rejection = ProfanityFilter.rejectionMessage(
      '$captionText ${_tags.join(' ')}',
    );
    if (rejection != null) {
      ZSnackBar.warning(context, rejection);
      return;
    }

    if (_photos.isEmpty) {
      ZSnackBar.warning(context, 'Добавьте фото для публикации');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ZSnackBar.error(context, 'Нужно войти в аккаунт');
      return;
    }
    final uid = user.uid;
    final authorName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : user.email?.split('@').first ?? 'Creator';

    // 0. Lokal 10 soniyalik AI cooldown (rad etilgan postlarni qayta-qayta yuborishni ham to'xtatadi)
    final lastAttempt = _lastAiCheckByUid[uid];
    if (lastAttempt != null) {
      final elapsed = DateTime.now().difference(lastAttempt);
      if (elapsed < _aiCooldown) {
        final leftSec =
            ((_aiCooldown - elapsed).inMilliseconds / 1000).ceil();
        ZSnackBar.warning(
          context,
          'Keyingi urinish uchun $leftSec soniya kuting.',
        );
        return;
      }
    }

    final repository = context.read<MomentRepository>();
    final moderationService = context.read<ContentModerationService>();

    setState(() => _publishStage = _PublishStage.checking);

    // Идентификаторы файлов, загруженных в ImageKit в рамках этого сохранения —
    // нужны для отката при любой ошибке.
    final uploadedFileIds = <String>[];
    try {
      // 1. Yangi post uchun Firestore limitini AI'dan OLDIN tekshiramiz
      if (!_isEditing) {
        final limitStatus = await repository.checkPostLimit(uid);
        if (!mounted) return;
        if (limitStatus.isDailyLimitReached) {
          ZSnackBar.warning(
            context,
            'Kunlik limit tugadi (${limitStatus.dailyLimit}/${limitStatus.dailyLimit}). '
            'Ertaga yana moment joylashingiz mumkin.',
          );
          return;
        }
        if (limitStatus.isCooldownActive) {
          ZSnackBar.warning(
            context,
            'Keyingi moment uchun ${limitStatus.remainingCooldownSeconds} soniya kuting.',
          );
          return;
        }
      }

      // Байты новых (локальных) фото нужны и для AI, и для загрузки.
      final localBytes = <_PhotoEntry, Uint8List>{};
      final moderationImages = <ModerationImage>[];
      for (final entry in _photos) {
        final attachment = entry.attachment;
        if (attachment == null) continue;
        final bytes = attachment.thumb ?? await attachment.file.readAsBytes();
        localBytes[entry] = bytes;
        moderationImages.add(
          ModerationImage(
            bytes: bytes,
            mimeType: _resolveMimeType(attachment.file),
          ),
        );
      }

      // 2. Gemini AI moderatsiyasi — barcha yangi rasmlar BITTA so‘rovda
      // (ImageKit'ga yuklashdan OLDIN).
      final moderation = await moderationService.checkMoment(
        caption: captionText,
        tags: List<String>.unmodifiable(_tags),
        images: moderationImages,
      );
      _lastAiCheckByUid[uid] = DateTime.now();

      if (!mounted) return;
      if (!moderation.allowed) {
        ZSnackBar.error(
          context,
          moderation.reason ?? 'Ushbu moment Setlog qoidalariga mos kelmaydi.',
          title: 'Kontent rad etildi',
        );
        return;
      }

      // 3. Tekshiruvdan o‘tdi — ImageKit va Firestore’ga yuklaymiz
      setState(() => _publishStage = _PublishStage.uploading);

      final fileUrls = <String>[];
      final fileIds = <String>[];
      for (final entry in _photos) {
        if (entry.isRemote) {
          fileUrls.add(entry.remoteUrl!);
          fileIds.add(entry.remoteFileId ?? '');
          continue;
        }
        final attachment = entry.attachment!;
        final stored = await repository.uploadPhoto(
          bytes: localBytes[entry]!,
          filename: attachment.name,
          contentType: _resolveMimeType(attachment.file),
        );
        uploadedFileIds.add(stored.id);
        fileUrls.add(stored.url);
        fileIds.add(stored.id);
      }

      if (_isEditing) {
        final post = widget.editing!;
        // Старые remote-файлы, которые пользователь убрал из поста.
        final keptRemoteIds = {
          for (final entry in _photos)
            if (entry.isRemote && (entry.remoteFileId ?? '').isNotEmpty)
              entry.remoteFileId!,
        };
        final removedRemoteIds = [
          for (final id in post.fileIds)
            if (id.isNotEmpty && !keptRemoteIds.contains(id)) id,
        ];

        await repository.updateMomentPost(
          uid: uid,
          postId: post.id,
          authorName: authorName,
          fileUrls: fileUrls,
          fileIds: fileIds,
          description: captionText,
          visibility: _selectedVisibility,
          music: _music,
          tags: List<String>.unmodifiable(_tags),
        );
        // Firestore обновлён — новые файлы уже используются, откат не нужен.
        uploadedFileIds.clear();

        // Удаляем из ImageKit только те старые фото, что убрал пользователь.
        for (final id in removedRemoteIds) {
          try {
            await repository.deletePhoto(id);
          } catch (e) {
            debugPrint('Failed to delete removed image ($id): $e');
          }
        }
      } else {
        await repository.createMomentPost(
          uid: uid,
          authorName: authorName,
          fileUrls: fileUrls,
          fileIds: fileIds,
          description: captionText,
          visibility: _selectedVisibility,
          music: _music,
          tags: List<String>.unmodifiable(_tags),
        );
        uploadedFileIds.clear();
      }

      if (!mounted) return;
      ZSnackBar.show(
        context,
        message: _isEditing ? 'Момент обновлён' : 'Момент опубликован',
        type: ZSnackType.success,
      );
      Navigator.of(context).maybePop(true);
    } catch (error) {
      // Откат: удаляем ВСЕ только что загруженные файлы.
      for (final id in uploadedFileIds) {
        try {
          await repository.deleteUploadedFile(id);
        } catch (_) {}
      }
      if (!mounted) return;
      if (error is PostLimitException) {
        ZSnackBar.warning(context, error.message);
      } else if (error is ImageKitException) {
        ZSnackBar.error(context, 'Ошибка ImageKit: ${error.message}');
      } else if (error is FirebaseException) {
        final message = error.code == 'permission-denied'
            ? 'Firestore запретил операцию. Примените правила командой '
                'firebase deploy --only firestore:rules.'
            : 'Ошибка Firebase (${error.code}): '
                  '${error.message ?? 'неизвестная ошибка'}';
        ZSnackBar.error(context, message);
      } else {
        ZSnackBar.error(context, 'Не удалось опубликовать: $error');
      }
    } finally {
      if (mounted) setState(() => _publishStage = _PublishStage.idle);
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

  String _resolveMimeType(XFile file) {
    final mime = file.mimeType?.trim();
    if (mime != null && mime.startsWith('image/')) return mime;
    final dot = file.name.lastIndexOf('.');
    final ext = (dot == -1 || dot == file.name.length - 1)
        ? ''
        : file.name.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'heic' => 'image/heic',
      'heif' => 'image/heif',
      'bmp' => 'image/bmp',
      _ => 'image/jpeg',
    };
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
    } else if (mounted) {
      ZSnackBar.error(context, 'Доступ к $label не предоставлен');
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
          side: BorderSide(color: Z.outline, width: 2),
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

  // ---- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final cardRadius = vk ? 20.0 : 28.0;
    final isPrivate = _selectedVisibility == MomentVisibility.private;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    final l10n = context.l10n;
    final header = ZHeader(
      title: _isEditing ? l10n.editMomentScreenTitle : l10n.shareMomentTitle,
      showBack: true,
    );
    // Планшет и двухэкранные устройства: слева превью, справа форма.
    final bool twoPane =
        ZLayout.widthOf(context) >= 720 || ZLayout.hasHinge(context);

    final Column previewSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PreviewCard(
          photos: _photos,
          controller: _previewController,
          activeIndex: _previewIndex,
          onPageChanged: (i) {
            if (mounted) setState(() => _previewIndex = i);
          },
          music: _music,
          picking: _picking,
          onPickPhoto: _onAttachTap,
          onOpenMusic: _openMusicPicker,
          onRemoveMusic: () => setState(() => _music = null),
        ),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          _PhotoStrip(
            photos: _photos,
            activeIndex: _previewIndex,
            picking: _picking,
            canAdd: _photos.length < _maxPhotosPerPost,
            onTap: _jumpToPhoto,
            onAdd: _onAttachTap,
            onRemove: _removePhoto,
          ),
        ],
      ],
    );

    final Column formSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        ZBlock(
          radius: cardRadius,
          lip: vk ? 0 : 3,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const ZIconTile(
                    icon: Icons.edit_note_rounded,
                    tone: ZTone.soft,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.captionAndTagsTitle,
                      style: Z.text(14.5, w: FontWeight.w800),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _caption,
                    builder: (_, value, _) {
                      final len = value.text.trim().length;
                      return ZBadge(
                        l10n.charsCount(len),
                        fill: Z.surface2,
                        color: Z.ink2,
                        size: 10.5,
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ZField(
                label: l10n.captionLabel,
                hint: l10n.captionHint,
                maxLines: 4,
                helper: l10n.captionHelper,
                controller: _caption,
              ),
              const SizedBox(height: 16),
              const ZDash(),
              const SizedBox(height: 14),
              _HashtagEditor(
                controller: _tagInput,
                tags: _tags,
                maxTags: _maxTags,
                suggestions: _suggestedTags,
                onAdd: _commitTags,
                onRemove: _removeTag,
                onSuggestion: _addTag,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ZBlock(
          radius: cardRadius,
          lip: vk ? 0 : 3,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ZIconTile(
                    icon: isPrivate
                        ? Icons.lock_outline_rounded
                        : Icons.public_rounded,
                    tone: isPrivate ? ZTone.secondary : ZTone.tertiary,
                    size: 30,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.audienceTitle,
                      style: Z.text(14.5, w: FontWeight.w800),
                    ),
                  ),
                  ZBadge(
                    isPrivate ? l10n.onlyFollowers : l10n.everyone,
                    fill: isPrivate ? Z.secondarySoft : Z.primarySoft,
                    color: isPrivate ? Z.onSecondarySoft : Z.onPrimarySoft,
                    size: 10.5,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _AudienceOption(
                      icon: Icons.public_rounded,
                      label: l10n.audiencePublic,
                      subtitle: l10n.everyone,
                      selected: !isPrivate,
                      onTap: () {
                        Z.hapticTap();
                        setState(
                          () => _selectedVisibility = MomentVisibility.public,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AudienceOption(
                      icon: Icons.lock_outline_rounded,
                      label: l10n.audiencePrivate,
                      subtitle: l10n.followers,
                      selected: isPrivate,
                      onTap: () {
                        Z.hapticTap();
                        setState(
                          () => _selectedVisibility = MomentVisibility.private,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ZBlock(
          radius: vk ? 18 : 24,
          lip: vk ? 0 : 3,
          child: _ActionRow(
            icon: Icons.branding_watermark_outlined,
            tone: ZTone.secondary,
            title: l10n.watermarkPhotoTitle,
            subtitle: l10n.watermarkPhotoSub,
            trailing: const ZChevron(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const WatermarkScreen(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _PublishButton(
          stage: _publishStage,
          isEditing: _isEditing,
          onTap: _publish,
        ),
        SizedBox(height: bottomSafe + 8),
      ],
    );

    if (twoPane) {
      return Scaffold(
        backgroundColor: Z.canvas,
        body: ZTwoPane(
          tabletStartWidth: 420,
          startPane: ZPage(
            children: [
              header,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: previewSection,
              ),
              SizedBox(height: bottomSafe + 8),
            ],
          ),
          endPane: ZPage(
            children: [
              SizedBox(height: MediaQuery.paddingOf(context).top + 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: formSection,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Z.canvas,
      body: ZPage(
        children: [
          header,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [...previewSection.children, formSection],
            ),
          ),
        ],
      ),
    );
  }
}

class _PublishButton extends StatelessWidget {
  const _PublishButton({
    required this.stage,
    required this.isEditing,
    required this.onTap,
  });

  final _PublishStage stage;
  final bool isEditing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final busy = stage != _PublishStage.idle;
    final label = switch (stage) {
      _PublishStage.checking => 'Checking content...',
      _PublishStage.uploading => isEditing ? 'Saving...' : 'Publishing...',
      _PublishStage.idle => isEditing ? 'Save Changes' : 'Publish Now',
    };

    return IgnorePointer(
      ignoring: busy,
      child: Opacity(
        opacity: busy ? 0.78 : 1,
        child: ZBlock(
          radius: Z.radiusPill,
          lip: vk ? 0 : 3,
          fill: Z.primary,
          onTap: busy ? null : onTap,
          child: SizedBox(
            height: vk ? 50 : 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy) ...[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Z.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Text(
                  label,
                  style: Z.text(15.5, w: FontWeight.w800, color: Z.onPrimary),
                ),
                if (!busy) ...[
                  const SizedBox(width: 8),
                  Icon(
                    isEditing
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                    size: 19,
                    color: Z.onPrimary,
                  ),
                ],
              ],
            ),
          ),
        ),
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
    final vk = Z.isVk;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Z.motionFast,
        curve: Z.motionCurve,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? Z.primarySoft : Z.surface2.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(vk ? 14 : 18),
          border: Border.all(
            color: selected ? (vk ? Z.primary : Z.outline) : Z.line,
            width: selected ? (vk ? 1.5 : 2) : 1,
          ),
          boxShadow: selected && !vk
              ? [
                  BoxShadow(
                    color: Z.outline,
                    offset: const Offset(0, 2),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: Z.motionFast,
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: selected ? Z.primary : Z.surface,
                borderRadius: BorderRadius.circular(vk ? 10 : 999),
                border: !vk
                    ? Border.all(
                        color: selected ? Z.outline : Z.line,
                        width: 1.5,
                      )
                    : null,
              ),
              child: Icon(
                icon,
                size: 16,
                color: selected ? Z.onPrimary : Z.ink2,
              ),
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
            if (selected)
              Icon(
                Icons.check_circle_rounded,
                size: 17,
                color: Z.primary,
              ),
          ],
        ),
      ),
    );
  }
}

class _HashtagEditor extends StatelessWidget {
  const _HashtagEditor({
    required this.controller,
    required this.tags,
    required this.maxTags,
    required this.suggestions,
    required this.onAdd,
    required this.onRemove,
    required this.onSuggestion,
  });

  final TextEditingController controller;
  final List<String> tags;
  final int maxTags;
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
        Row(
          children: [
            Text(
              'Hashtags',
              style: Z.text(12.5, w: Z.isVk ? FontWeight.w700 : FontWeight.w800),
            ),
            const Spacer(),
            Text(
              '${tags.length} / $maxTags',
              style: Z.text(11, w: FontWeight.w700, color: Z.ink3),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ZField(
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
                        style: Z.text(11, w: FontWeight.w800, color: Z.ink3),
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

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({super.key, required this.tag, required this.onTap});

  final String tag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - t)),
          child: child,
        ),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 6, 11, 6),
          decoration: BoxDecoration(
            color: vk ? Z.surface2 : Z.surface,
            borderRadius: BorderRadius.circular(vk ? 10 : 999),
            border: Border.all(
              color: vk ? Z.cardBorder : Z.line,
              width: vk ? 1 : 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 13, color: Z.primary),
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

class _TagChip extends StatelessWidget {
  const _TagChip({super.key, required this.tag, required this.onRemove});

  final String tag;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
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
          borderRadius: BorderRadius.circular(vk ? 10 : 999),
          border: vk ? null : Border.all(color: Z.outline, width: 1.5),
          boxShadow: vk
              ? null
              : [
                  BoxShadow(
                    color: Z.outline,
                    offset: const Offset(0, 2),
                    blurRadius: 0,
                  ),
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
              child: Icon(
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

/// Одна фотография в редакторе: либо уже загруженная (remote), либо только что
/// выбранная пользователем (local). Позволяет смешивать существующие и новые
/// фото, добавлять, удалять и заменять их.
class _PhotoEntry {
  const _PhotoEntry.local(_Attachment this.attachment)
    : remoteUrl = null,
      remoteFileId = null;

  const _PhotoEntry.remote({
    required String this.remoteUrl,
    required String this.remoteFileId,
  }) : attachment = null;

  final _Attachment? attachment;
  final String? remoteUrl;
  final String? remoteFileId;

  bool get isRemote => remoteUrl != null;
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

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.photos,
    required this.controller,
    required this.activeIndex,
    required this.onPageChanged,
    required this.music,
    required this.picking,
    required this.onPickPhoto,
    required this.onOpenMusic,
    required this.onRemoveMusic,
  });

  final List<_PhotoEntry> photos;
  final PageController controller;
  final int activeIndex;
  final ValueChanged<int> onPageChanged;
  final MomentMusic? music;
  final bool picking;
  final VoidCallback onPickPhoto;
  final VoidCallback onOpenMusic;
  final VoidCallback onRemoveMusic;

  Widget _buildPhoto(_PhotoEntry entry) {
    if (entry.isRemote) {
      return CachedNetworkImage(
        imageUrl: entry.remoteUrl!,
        fit: BoxFit.cover,
        placeholder: (_, _) => const ShimmerBox(radius: 0),
        errorWidget: (_, _, _) =>
            _EmptyPreview(picking: false, onPick: onPickPhoto),
      );
    }
    final thumb = entry.attachment?.thumb;
    if (thumb == null) {
      return Center(child: Icon(Icons.image_outlined, color: Z.artInk));
    }
    return Image.memory(
      thumb,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) =>
          _EmptyPreview(picking: false, onPick: onPickPhoto),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final count = photos.length;
    final hasImage = count > 0;
    final safeIndex = count == 0 ? 0 : activeIndex.clamp(0, count - 1);

    return ZBlock(
      radius: vk ? 20 : 28,
      lip: vk ? 0 : 4,
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              PageView.builder(
                controller: controller,
                itemCount: count,
                onPageChanged: onPageChanged,
                itemBuilder: (context, i) => _buildPhoto(photos[i]),
              )
            else
              _EmptyPreview(picking: picking, onPick: onPickPhoto),
            if (hasImage) ...[
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 76,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x66000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 110,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0x73000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (hasImage && count > 1)
              Positioned(
                top: 12,
                left: 12,
                child: _GlassPill(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_library_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${safeIndex + 1} / $count',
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
                        Icons.add_photo_alternate_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Add',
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
    final vk = Z.isVk;
    final dark = Z.isDark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: picking ? null : onPick,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? [Z.surface2, Z.surface]
                : [Z.primarySoft.withValues(alpha: 0.55), Z.surface],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -40,
              right: -40,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Z.primary.withValues(alpha: dark ? 0.18 : 0.12),
                      Z.primary.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 76),
              child: CustomPaint(
                painter: _DashedRRectPainter(
                  color: Z.primary.withValues(alpha: dark ? 0.32 : 0.28),
                  radius: vk ? 14 : 22,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: Z.primarySoft,
                            shape: vk ? BoxShape.rectangle : BoxShape.circle,
                            borderRadius: vk ? BorderRadius.circular(22) : null,
                            border: Border.all(
                              color: vk
                                  ? Z.primary.withValues(alpha: 0.28)
                                  : Z.outline,
                              width: vk ? 1.5 : 2,
                            ),
                            boxShadow: vk
                                ? [
                                    BoxShadow(
                                      color: Z.primary.withValues(alpha: 0.16),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ]
                                : [
                                    BoxShadow(
                                      color: Z.outline,
                                      offset: const Offset(0, 3),
                                      blurRadius: 0,
                                    ),
                                  ],
                          ),
                          child: picking
                              ? Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Z.primary,
                                    ),
                                  ),
                                )
                              : Icon(
                                  Icons.add_photo_alternate_rounded,
                                  size: 32,
                                  color: Z.onPrimarySoft,
                                ),
                        ),
                        const SizedBox(height: 16),
                        Text('Добавьте фото', style: Z.display(21)),
                        const SizedBox(height: 6),
                        Text(
                          'Галерея, камера или файлы • до 5 фото, 10 МБ каждое',
                          textAlign: TextAlign.center,
                          style: Z.text(12.5, color: Z.ink2, height: 1.35),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Z.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.upload_rounded,
                                size: 15,
                                color: Z.onPrimary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Выбрать фото',
                                style: Z.text(
                                  12,
                                  w: FontWeight.w800,
                                  color: Z.onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dash = 7.0;
    const gap = 5.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding:
              padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.46),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
    if (onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}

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
      child: Center(
        child: Icon(Icons.music_note_rounded, size: 18, color: Z.artInk),
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.photos,
    required this.activeIndex,
    required this.picking,
    required this.canAdd,
    required this.onTap,
    required this.onAdd,
    required this.onRemove,
  });

  final List<_PhotoEntry> photos;
  final int activeIndex;
  final bool picking;
  final bool canAdd;
  final void Function(int) onTap;
  final VoidCallback onAdd;
  final void Function(int) onRemove;

  @override
  Widget build(BuildContext context) {
    final showAdd = canAdd;
    return SizedBox(
      height: 66,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: photos.length + (showAdd ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          if (i == photos.length) {
            return _AddTile(picking: picking, onTap: onAdd);
          }
          return _ThumbTile(
            entry: photos[i],
            isCover: i == 0,
            active: i == activeIndex,
            onTap: () => onTap(i),
            onRemove: () => onRemove(i),
          );
        },
      ),
    );
  }
}

class _ThumbTile extends StatelessWidget {
  const _ThumbTile({
    required this.entry,
    required this.isCover,
    required this.active,
    required this.onTap,
    required this.onRemove,
  });

  final _PhotoEntry entry;
  final bool isCover;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return SizedBox(
      width: 66,
      height: 66,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Z.surface2,
                  borderRadius: BorderRadius.circular(vk ? 14 : 18),
                  border: Border.all(
                    color: active
                        ? Z.primary
                        : (vk ? Z.cardBorder : Z.outline),
                    width: active ? 2.4 : (vk ? 1 : 2),
                  ),
                ),
                child: _thumb(),
              ),
            ),
            if (isCover)
              Positioned(
                left: 3,
                bottom: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Обложка',
                    style: Z.text(
                      8.5,
                      w: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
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
                    color: Z.inverse,
                    shape: BoxShape.circle,
                    border: Border.all(color: Z.surface, width: 1.5),
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: Z.onInverse,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumb() {
    if (entry.isRemote) {
      return CachedNetworkImage(
        imageUrl: entry.remoteUrl!,
        fit: BoxFit.cover,
        placeholder: (_, _) => const ShimmerBox(radius: 0),
        errorWidget: (_, _, _) => Icon(Icons.image_outlined, color: Z.artInk),
      );
    }
    final thumb = entry.attachment?.thumb;
    if (thumb == null) {
      return Icon(Icons.image_outlined, color: Z.artInk);
    }
    return Image.memory(thumb, fit: BoxFit.cover, gaplessPlayback: true);
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.picking, required this.onTap});

  final bool picking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: picking ? null : onTap,
      child: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: Z.primarySoft,
          borderRadius: BorderRadius.circular(vk ? 14 : 18),
          border: Border.all(
            color: vk ? Z.primary.withValues(alpha: 0.35) : Z.outline,
            width: vk ? 1.2 : 2,
          ),
        ),
        child: picking
            ? Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Z.onPrimarySoft,
                  ),
                ),
              )
            : Icon(Icons.add_rounded, size: 28, color: Z.onPrimarySoft),
      ),
    );
  }
}
