import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/service/klipy_service.dart';
import 'package:share_moment/src/core/utils/curse_words_check.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/klipy_picker.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/widgets/shimmer_box.dart';

/// Строка ввода комментария с поддержкой текста, GIF (KLIPY) и фото
/// (галерея + ImageKit Storage). Умеет отвечать в ветке ([replyTo]).
class CommentComposer extends StatefulWidget {
  const CommentComposer({
    super.key,
    required this.postId,
    required this.uid,
    required this.controller,
    required this.focusNode,
    this.replyTo,
    this.onCancelReply,
    this.onSent,
  });

  final String postId;
  final String uid;
  final TextEditingController controller;
  final FocusNode focusNode;
  final MomentComment? replyTo;
  final VoidCallback? onCancelReply;

  /// Вызывается после успешной отправки с созданным комментарием — экран
  /// может показать его сразу, не дожидаясь потока Firestore.
  final ValueChanged<MomentComment>? onSent;

  @override
  State<CommentComposer> createState() => _CommentComposerState();
}

class _CommentComposerState extends State<CommentComposer> {
  final ImagePicker _picker = ImagePicker();
  MomentRepository? _momentRepo;

  GifItem? _gif;
  String? _imageUrl;
  String? _imageFileId;
  Uint8List? _imageBytes;
  bool _uploading = false;
  bool _sending = false;

  bool get _canSend =>
      widget.controller.text.trim().isNotEmpty ||
      _gif != null ||
      _imageUrl != null;

  @override
  void initState() {
    super.initState();
    _momentRepo = context.read<MomentRepository>();
    widget.controller.addListener(_onTextChanged);
    widget.focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _deleteOrphanImage();
    widget.controller.removeListener(_onTextChanged);
    widget.focusNode.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _deleteOrphanImage() {
    final orphanId = _imageFileId;
    _imageFileId = null;
    if (orphanId != null && orphanId.isNotEmpty) {
      unawaited(_momentRepo?.deleteUploadedFile(orphanId));
    }
  }

  void _onTextChanged() => setState(() {});

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickGif() async {
    final gif = await showKlipyPicker(context);
    if (gif == null || !mounted) return;
    _deleteOrphanImage();
    setState(() {
      _gif = gif;
      _imageUrl = null;
      _imageBytes = null;
      _uploading = false;
    });
  }

  Future<void> _pickPhoto() async {
    if (_uploading) return;
    final repository = _momentRepo ?? context.read<MomentRepository>();
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      _deleteOrphanImage();
      setState(() {
        _uploading = true;
        _imageBytes = bytes;
        _imageUrl = null;
        _gif = null;
      });

      final stored = await repository.uploadPhoto(
        bytes: bytes,
        filename: picked.name,
        contentType: picked.mimeType,
      );
      if (!mounted || !_uploading) {
        unawaited(repository.deleteUploadedFile(stored.id));
        return;
      }
      setState(() {
        _imageUrl = stored.url;
        _imageFileId = stored.id;
        _uploading = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _imageBytes = null;
      });
      _showError('Не удалось открыть галерею: ${e.message ?? e.code}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _imageBytes = null;
      });
      _showError('Не удалось загрузить фото: $e');
    }
  }

  void _clearAttachments({bool deleteOrphan = true}) {
    if (deleteOrphan) {
      _deleteOrphanImage();
    } else {
      _imageFileId = null;
    }
    setState(() {
      _gif = null;
      _imageUrl = null;
      _imageBytes = null;
      _uploading = false;
    });
  }

  Future<void> _send() async {
    if (_sending || !_canSend || _uploading) return;
    final text = widget.controller.text.trim();

    final rejection = ProfanityFilter.rejectionMessage(text);
    if (rejection != null) {
      _showError(rejection);
      return;
    }

    setState(() => _sending = true);
    try {
      final created = await (_momentRepo ?? context.read<MomentRepository>())
          .addComment(
            postId: widget.postId,
            uid: widget.uid,
            text: text,
            parentId: widget.replyTo?.id,
            gifUrl: _gif?.url,
            imageUrl: _imageUrl,
          );
      widget.controller.clear();
      _clearAttachments(deleteOrphan: false);
      widget.onSent?.call(created);
    } catch (e) {
      _showError('Не удалось отправить: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Z.danger),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Z.bg.withValues(alpha: 0.9),
                Z.surface.withValues(alpha: 0.97),
              ],
            ),
            border: Border(
              top: BorderSide(color: Z.line.withValues(alpha: 0.8)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: _buildAboveInput(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _RoundIcon(
                        icon: Icons.gif_box_outlined,
                        active: _gif != null,
                        onTap: _pickGif,
                      ),
                      const SizedBox(width: 6),
                      _RoundIcon(
                        icon: Icons.image_outlined,
                        active: _imageUrl != null || _imageBytes != null,
                        onTap: _pickPhoto,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 46),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Z.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: widget.focusNode.hasFocus
                                  ? Z.primary.withValues(alpha: 0.72)
                                  : Z.line,
                              width: widget.focusNode.hasFocus ? 1.5 : 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Z.primary.withValues(
                                  alpha: widget.focusNode.hasFocus
                                      ? 0.1
                                      : 0.035,
                                ),
                                blurRadius: widget.focusNode.hasFocus ? 16 : 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: widget.controller,
                            focusNode: widget.focusNode,
                            minLines: 1,
                            maxLines: 5,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: Z.text(13.5, w: FontWeight.w600),
                            decoration: InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                              hintText: 'Добавить комментарий…',
                              hintStyle: Z.text(13.5, color: Z.ink3),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SendButton(
                        enabled: _canSend && !_uploading,
                        sending: _sending,
                        onTap: _send,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAboveInput() {
    final replyTo = widget.replyTo;
    final hasAttachment = _gif != null || _imageBytes != null || _uploading;
    if (replyTo == null && !hasAttachment) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (replyTo != null)
            _ReplyChip(comment: replyTo, onCancel: widget.onCancelReply),
          if (replyTo != null && hasAttachment) const SizedBox(height: 8),
          if (hasAttachment)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: _AttachmentPreview(
                key: ValueKey(_imageBytes != null ? 'uploading' : 'gif'),
                gifUrl: _gif?.previewUrl,
                imageBytes: _imageBytes,
                uploading: _uploading,
                onRemove: _clearAttachments,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReplyChip extends StatelessWidget {
  const _ReplyChip({required this.comment, this.onCancel});

  final MomentComment comment;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final name = comment.userName.trim().isEmpty
        ? 'пользователю'
        : comment.userName.trim();
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: Z.primarySoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Z.primary.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.reply, size: 15, color: Z.onPrimarySoft),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Ответ @$name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Z.text(12, w: FontWeight.w700, color: Z.onPrimarySoft),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              onPressed: onCancel,
              tooltip: context.l10n.cancelReplyTooltip,
              padding: EdgeInsets.zero,
              iconSize: 17,
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close, color: Z.onPrimarySoft),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({
    super.key,
    this.gifUrl,
    this.imageBytes,
    this.uploading = false,
    required this.onRemove,
  });

  final String? gifUrl;
  final Uint8List? imageBytes;
  final bool uploading;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 96,
            constraints: const BoxConstraints(minWidth: 96),
            decoration: BoxDecoration(
              border: Border.all(color: Z.line, width: 1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: _buildMedia(),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(3),
              child: const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
        if (uploading)
          const Positioned(left: 4, bottom: 4, child: _UploadingBadge()),
      ],
    );
  }

  Widget _buildMedia() {
    if (imageBytes != null) {
      return Image.memory(
        imageBytes!,
        fit: BoxFit.cover,
        width: 96,
        height: 96,
      );
    }
    if (gifUrl != null) {
      return CachedNetworkImage(
        imageUrl: gifUrl!,
        fit: BoxFit.cover,
        width: 96,
        height: 96,
        placeholder: (_, _) =>
            const ShimmerBox(width: 96, height: 96, radius: 0),
        errorWidget: (_, _, _) => SizedBox(
          width: 96,
          height: 96,
          child: ColoredBox(
            color: Z.surface2,
            child: Icon(Icons.broken_image_outlined, color: Z.ink3),
          ),
        ),
      );
    }
    return const ShimmerBox(width: 96, height: 96, radius: 0);
  }
}

class _UploadingBadge extends StatelessWidget {
  const _UploadingBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          SizedBox(
            width: 11,
            height: 11,
            child: CircularProgressIndicator(
              strokeWidth: 1.6,
              color: Colors.white,
            ),
          ),
          SizedBox(width: 6),
          Text(
            'Загрузка…',
            style: TextStyle(color: Colors.white, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: active ? Z.primarySoft : Z.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? Z.primary.withValues(alpha: 0.35) : Z.line,
          ),
        ),
        child: Icon(icon, size: 20, color: active ? Z.onPrimarySoft : Z.ink2),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.enabled,
    required this.sending,
    required this.onTap,
  });

  final bool enabled;
  final bool sending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: enabled ? Z.primary : Z.surface2,
          shape: BoxShape.circle,
          border: Border.all(
            color: enabled ? Z.primary.withValues(alpha: 0.3) : Z.line,
          ),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: Z.primary.withValues(alpha: 0.14),
                    offset: Offset(0, 3),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Center(
          child: sending
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Z.onPrimary,
                  ),
                )
              : Icon(
                  Icons.send_rounded,
                  size: 19,
                  color: enabled ? Z.onPrimary : Z.ink3,
                ),
        ),
      ),
    );
  }
}
