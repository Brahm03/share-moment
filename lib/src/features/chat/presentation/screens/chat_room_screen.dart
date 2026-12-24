import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/service/klipy_service.dart';
import 'package:share_moment/src/core/service/push_notification_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/model/chat_message.dart';
import 'package:share_moment/src/features/chat/presentation/widgets/chat_widgets.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/klipy_picker.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/photo_viewer.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Экран переписки 1:1: текст, фото (ImageKit), GIF (KLIPY), шаринг постов,
/// ответы (reply), удаление своих сообщений и статус прочтения.
class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
    required this.conversation,
    this.embedded = false,
  });

  final ChatConversation conversation;

  /// Встроенный режим: экран открыт внутри правой панели мастер-детейл
  /// раскладки (планшет / двухэкранное устройство), а не как push-маршрут.
  /// В нём прячем кнопку «назад» — переписку закрывают повторным тапом.
  final bool embedded;

  static Future<void> open(
    BuildContext context,
    ChatConversation conversation,
  ) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatRoomScreen(conversation: conversation),
      ),
    );
  }

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  static const int _pageStep = 50;

  PushNotificationService? _pushService;
  MomentRepository? _momentRepo;
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final List<ChatMessage> _messages = [];
  StreamSubscription < List < ChatMessage > >? _messagesSub;
  StreamSubscription < ChatConversation? >? _conversationSub;

  late ChatConversation _conversation = widget.conversation;
  String _myUid = '';
  int _limit = _pageStep;
  bool _loading = true;
  String? _error;

  ChatMessage? _replyTo;
  GifItem? _gif;
  Uint8List? _imageBytes;
  String? _uploadedImageUrl;
  String? _uploadedImageId;
  bool _uploading = false;
  bool _sending = false;

  bool get _canSend =>
      !_sending &&
      !_uploading &&
      (_input.text.trim().isNotEmpty ||
          _gif != null ||
          _uploadedImageUrl != null);

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _input.addListener(_onInputChanged);
    _scroll.addListener(_onScroll);
    _pushService = context.read<PushNotificationService>();
    _momentRepo = context.read<MomentRepository>();
    _pushService?.setActiveConversation(widget.conversation.id);
    _subscribeConversation();
    _subscribeMessages();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ChatRepository>().markRead(
        conversationId: _conversation.id,
        uid: _myUid,
      );
    });
  }

  @override
  void dispose() {
    _deleteOrphanImage();
    _messagesSub?.cancel();
    _conversationSub?.cancel();
    _input.removeListener(_onInputChanged);
    _scroll.removeListener(_onScroll);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    _pushService?.clearActiveConversation(widget.conversation.id);
    super.dispose();
  }

  void _deleteOrphanImage() {
    final orphanId = _uploadedImageId;
    _uploadedImageId = null;
    if (orphanId != null && orphanId.isNotEmpty) {
      unawaited(_momentRepo?.deleteUploadedFile(orphanId));
    }
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    // В `reverse: true` максимальный скролл — самые старые загруженные сообщения.
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 200 && _messages.length >= _limit) {
      _limit += _pageStep;
      _subscribeMessages();
    }
  }

  void _subscribeConversation() {
    _conversationSub?.cancel();
    _conversationSub = context
        .read<ChatRepository>()
        .watchConversation(widget.conversation.id, _myUid)
        .listen((updated) {
          if (!mounted || updated == null) return;
          setState(() => _conversation = updated);
        }, onError: (_) {});
  }

  void _subscribeMessages() {
    final repository = context.read<ChatRepository>();
    _messagesSub?.cancel();
    _messagesSub = repository
        .watchMessages(widget.conversation.id, limit: _limit)
        .listen(
          (items) {
            if (!mounted) return;
            setState(() {
              _messages
                ..clear()
                ..addAll(items);
              _loading = false;
              _error = null;
            });
            if (items.isNotEmpty && items.first.senderUid != _myUid) {
              repository.markRead(
                conversationId: widget.conversation.id,
                uid: _myUid,
              );
            }
          },
          onError: (e) {
            if (!mounted) return;
            setState(() {
              _loading = false;
              _error = 'Could not load messages: $e';
            });
          },
        );
  }

  // ---- Media picking ------------------------------------------------------

  Future<void> _pickGif() async {
    final gif = await showKlipyPicker(context);
    if (gif == null || !mounted) return;
    _deleteOrphanImage();
    setState(() {
      _gif = gif;
      _imageBytes = null;
      _uploadedImageUrl = null;
      _uploading = false;
    });
  }

  Future<void> _pickPhoto() async {
    if (_uploading) return;
    final source = await _showPhotoSourceSheet(context);
    if (source == null || !mounted) return;

    final momentRepo = _momentRepo ?? context.read<MomentRepository>();
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      _deleteOrphanImage();
      setState(() {
        _uploading = true;
        _imageBytes = bytes;
        _uploadedImageUrl = null;
        _gif = null;
      });

      final stored = await momentRepo.uploadPhoto(
        bytes: bytes,
        filename: picked.name.isEmpty ? 'chat_photo.jpg' : picked.name,
        contentType: picked.mimeType,
      );
      if (!mounted || !_uploading) {
        unawaited(momentRepo.deleteUploadedFile(stored.id));
        return;
      }
      setState(() {
        _uploadedImageUrl = stored.url;
        _uploadedImageId = stored.id;
        _uploading = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _imageBytes = null;
        _uploadedImageUrl = null;
        _uploadedImageId = null;
      });
      ZSnackBar.error(context, 'Could not pick photo: ${e.message ?? e.code}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _imageBytes = null;
        _uploadedImageUrl = null;
        _uploadedImageId = null;
      });
      ZSnackBar.error(context, 'Upload failed: $e');
    }
  }

  void _clearAttachment() {
    _deleteOrphanImage();
    setState(() {
      _gif = null;
      _imageBytes = null;
      _uploadedImageUrl = null;
      _uploading = false;
    });
  }

  // ---- Send / Reply / Delete ----------------------------------------------

  void _startReply(ChatMessage message) {
    HapticFeedback.selectionClick();
    setState(() => _replyTo = message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  Future<void> _send() async {
    if (!_canSend) return;

    final text = _input.text.trim();
    final imageUrl = _uploadedImageUrl;
    final imageId = _uploadedImageId;
    final gifUrl = _gif?.url;
    final me = currentChatMember(context);
    final other = _conversation.otherThan(me.uid);

    final reply = _replyTo?.toReply(
      senderName: _replyTo!.isMine(me.uid) ? me.displayName : other.displayName,
    );

    // Сбрасываем ID до отправки, чтобы dispose() не удалил отправляемый файл.
    _uploadedImageId = null;
    setState(() => _sending = true);
    try {
      await context.read<ChatRepository>().sendMessage(
        me: me,
        other: other,
        text: text,
        imageUrl: imageUrl,
        imageFileId: imageId,
        gifUrl: gifUrl,
        replyTo: reply,
      );
      if (!mounted) return;
      _input.clear();
      setState(() {
        _replyTo = null;
        _gif = null;
        _imageBytes = null;
        _uploadedImageUrl = null;
      });
    } catch (e) {
      if (mounted) {
        if (_uploadedImageUrl == imageUrl) {
          _uploadedImageId = imageId;
        }
        ZSnackBar.error(context, 'Could not send: $e');
      } else if (imageId != null && imageId.isNotEmpty) {
        unawaited(_momentRepo?.deleteUploadedFile(imageId));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openMessageActions(ChatMessage message) async {
    HapticFeedback.mediumImpact();
    final isMine = message.isMine(_myUid);

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      constraints: ZLayout.sheetConstraints(context),
      builder: (ctx) =>
          _MessageActionsSheet(canCopy: message.hasText, canDelete: isMine),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case 'reply':
        _startReply(message);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.text));
        if (mounted) ZSnackBar.info(context, 'Copied to clipboard');
      case 'delete':
        await _deleteMessage(message);
    }
  }

  Future<void> _deleteMessage(ChatMessage message) async {
    try {
      await context.read<ChatRepository>().deleteMessage(
        conversationId: _conversation.id,
        messageId: message.id,
      );
      final fileId = message.imageFileId;
      if (fileId != null && fileId.isNotEmpty) {
        unawaited(_momentRepo?.deleteUploadedFile(fileId));
      }
    } catch (e) {
      if (mounted) ZSnackBar.error(context, 'Could not delete: $e');
    }
  }

  // ---- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final other = _conversation.otherThan(_myUid);
    final latestSeen = _conversation.isLastMessageSeenByOther(_myUid);

    return Scaffold(
      backgroundColor: Z.canvas,
      // В скине VK верхняя системная зона не резервируется: контент идёт под
      // статус-бар, а ZHeader сам добавляет отступ под него.
      body: ZSafeArea(
        child: Column(
          children: [
            ZHeader(
              showBack: !widget.embedded,
              titleWidget: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: other.uid.isEmpty
                    ? null
                    : () => UserProfileScreen.open(context, uid: other.uid),
                child: Row(
                  children: [
                    ChatAvatar(
                      photoUrl: other.photoUrl,
                      size: 36,
                      tone: other.uid.hashCode,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            other.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Z.display(18),
                          ),
                          Text(
                            other.handle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Z.text(
                              11,
                              w: FontWeight.w600,
                              color: Z.ink3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(child: _buildMessagesBody(other, latestSeen)),
            _Composer(
              controller: _input,
              focusNode: _focus,
              replyTo: _replyTo,
              replyAuthorName: _replyTo == null
                  ? null
                  : (_replyTo!.isMine(_myUid) ? 'You' : other.displayName),
              gifPreviewUrl: _gif?.previewUrl,
              imageBytes: _imageBytes,
              uploading: _uploading,
              sending: _sending,
              canSend: _canSend,
              onCancelReply: () => setState(() => _replyTo = null),
              onClearAttachment: _clearAttachment,
              onPickPhoto: _pickPhoto,
              onPickGif: _pickGif,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagesBody(ChatMember other, bool latestSeen) {
    if (_loading && _messages.isEmpty) {
      return const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2.6),
        ),
      );
    }

    if (_error != null && _messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ZBlock(
            radius: 22,
            padding: const EdgeInsets.all(16),
            onTap: () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _subscribeMessages();
            },
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, color: Z.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _error!,
                    style: Z.text(13, w: FontWeight.w600, color: Z.ink2),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return _RoomEmptyState(name: other.displayName);
    }

    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final message = _messages[index];
        final isMine = message.isMine(_myUid);
        final isNewest = index == 0;

        // Показываем разделитель даты над первым сообщением дня.
        final showDate =
            message.createdAt != null &&
            (index == _messages.length - 1 ||
                !isSameCalendarDay(
                  message.createdAt,
                  _messages[index + 1].createdAt,
                ));

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showDate) _DateDivider(date: message.createdAt!),
            _SwipeToReply(
              key: ValueKey(message.id),
              onReply: () => _startReply(message),
              child: _MessageBubble(
                message: message,
                isMine: isMine,
                showSeen: isNewest && isMine,
                isSeen: latestSeen,
                photoUrl: other.photoUrl,
                tone: other.uid.hashCode,
                onLongPress: () => _openMessageActions(message),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DateDivider extends StatelessWidget {
  const _DateDivider({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Z.surface2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Z.line, width: 1.4),
          ),
          child: Text(
            formatChatDateDivider(date),
            style: Z.text(11, w: FontWeight.w800, color: Z.ink2),
          ),
        ),
      ),
    );
  }
}

/// Свайп вправо по сообщению — мгновенный ответ (без удаления элемента).
class _SwipeToReply extends StatelessWidget {
  const _SwipeToReply({super.key, required this.child, required this.onReply});

  final Widget child;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('swipe_${key.toString()}'),
      direction: DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.16},
      confirmDismiss: (_) async {
        onReply();
        return false;
      },
      background: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 10),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Z.primarySoft,
              shape: BoxShape.circle,
              border: Border.all(color: Z.outline, width: 1.5),
            ),
            child: Icon(Icons.reply_rounded, size: 18, color: Z.onPrimarySoft),
          ),
        ),
      ),
      child: child,
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.showSeen,
    required this.isSeen,
    required this.photoUrl,
    required this.tone,
    required this.onLongPress,
  });

  final ChatMessage message;
  final bool isMine;
  final bool showSeen;
  final bool isSeen;
  final String? photoUrl;
  final int tone;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.skin == AppSkin.vk;
    final bool vkLightMine = vk && isMine && !Z.isDark;

    final textColor = vkLightMine ? Z.ink : (isMine ? Z.onPrimary : Z.ink);
    final metaColor = vkLightMine
        ? Z.ink3
        : (isMine ? Z.onPrimary.withValues(alpha: 0.78) : Z.ink3);
    final seenColor = vkLightMine ? Z.primary : Z.onPrimary;

    final mediaUrl = message.imageUrl ?? message.gifUrl;
    final heroTag = 'chat_media_${message.id}';
    final compactMedia =
        (message.hasMedia || message.hasSharedPost) &&
        !message.hasText &&
        message.replyTo == null;

    final contentPadding = EdgeInsets.fromLTRB(
      compactMedia ? 6 : (vk ? 13 : 12),
      (message.hasMedia || message.hasSharedPost) && message.replyTo == null
          ? 6
          : (vk ? 9 : 10),
      compactMedia ? 6 : (vk ? 13 : 12),
      vk ? 7 : 8,
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.replyTo != null) ...[
          _ReplyQuote(
            reply: message.replyTo!,
            isMine: isMine,
            vkLightMine: vkLightMine,
          ),
          const SizedBox(height: 8),
        ],
        if (message.hasSharedPost) ...[
          _SharedPostCard(
            shared: message.sharedPost!,
            isMine: isMine,
            vkLightMine: vkLightMine,
          ),
          if (message.hasText) const SizedBox(height: 8),
        ],
        if (mediaUrl != null) ...[
          _BubbleMedia(
            url: mediaUrl,
            heroTag: heroTag,
            isGif: message.hasGif,
          ),
          if (message.hasText) const SizedBox(height: 8),
        ],
        if (message.hasText)
          Text(
            message.text,
            style: Z.text(
              14.5,
              w: vk ? FontWeight.w500 : FontWeight.w600,
              color: textColor,
              height: 1.35,
            ),
          ),
        SizedBox(height: vk ? 3 : 4),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compactMedia ? 4 : 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatMessageTime(message.createdAt),
                style: Z.text(
                  10.5,
                  w: vk ? FontWeight.w600 : FontWeight.w700,
                  color: metaColor,
                ),
              ),
              if (showSeen) ...[
                const SizedBox(width: 4),
                Icon(
                  isSeen ? Icons.done_all_rounded : Icons.done_rounded,
                  size: 14,
                  color: isSeen ? seenColor : metaColor,
                ),
              ],
            ],
          ),
        ),
      ],
    );

    final bubble = GestureDetector(
      onLongPress: onLongPress,
      child: vk
          ? Container(
              padding: contentPadding,
              decoration: BoxDecoration(
                color: isMine
                    ? (Z.isDark ? Z.primary : const Color(0xFFCCE4FF))
                    : Z.surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMine ? 16 : 5),
                  bottomRight: Radius.circular(isMine ? 5 : 16),
                ),
                border: Border.all(color: Z.cardBorder, width: 0.6),
                boxShadow: [
                  BoxShadow(
                    color: Z.glassShadow,
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: content,
            )
          : ZBlock(
              radius: 20,
              lip: 3,
              border: 2,
              fill: isMine ? Z.primary : Z.surface,
              padding: contentPadding,
              child: content,
            ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final constrained = ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(constraints.maxWidth * 0.74, 460),
          ),
          child: bubble,
        );

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: isMine
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMine) ...[
                ChatAvatar(photoUrl: photoUrl, size: 30, tone: tone),
                const SizedBox(width: 8),
              ],
              constrained,
            ],
          ),
        );
      },
    );
  }
}

class _SharedPostCard extends StatelessWidget {
  const _SharedPostCard({
    required this.shared,
    required this.isMine,
    this.vkLightMine = false,
  });

  final SharedMomentPost shared;
  final bool isMine;
  final bool vkLightMine;

  Future<void> _openPost(BuildContext context) async {
    MomentPost post = shared.toMomentPost();
    if (shared.postId.isNotEmpty) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('overall')
            .doc(shared.postId)
            .get();
        final data = doc.data();
        if (doc.exists && data != null) {
          post = MomentPost.fromMap(id: doc.id, map: data);
        }
      } catch (_) {}
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MomentPostDetailScreen(posts: [post]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final author = shared.authorName.trim().isNotEmpty
        ? shared.authorName.trim()
        : 'Setlog';
    final useLightOverlay = isMine && !vkLightMine;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 260.0);
        return GestureDetector(
          onTap: () => _openPost(context),
      child: Container(
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: useLightOverlay
              ? Colors.white.withValues(alpha: 0.14)
              : (vkLightMine
                    ? Colors.black.withValues(alpha: 0.06)
                    : Z.surface2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: useLightOverlay
                ? Colors.white.withValues(alpha: 0.28)
                : (vkLightMine
                      ? Colors.black.withValues(alpha: 0.12)
                      : Z.line),
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (shared.fileUrl.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: shared.fileUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const ShimmerBox(radius: 0),
                      errorWidget: (_, _, _) => ColoredBox(
                        color: Z.surface2,
                        child: Icon(Icons.broken_image_outlined, color: Z.ink3),
                      ),
                    )
                  else
                    ColoredBox(
                      color: Z.primarySoft,
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: Z.onPrimarySoft,
                      ),
                    ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Moment',
                            style: Z.text(
                              10,
                              w: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(
                      12.5,
                      w: FontWeight.w800,
                      color: useLightOverlay ? Z.onPrimary : Z.ink,
                    ),
                  ),
                  if (shared.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      shared.description.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Z.text(
                        11.5,
                        w: FontWeight.w600,
                        color: useLightOverlay
                            ? Z.onPrimary.withValues(alpha: 0.85)
                            : Z.ink2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
        );
      },
    );
  }
}

class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({
    required this.reply,
    required this.isMine,
    this.vkLightMine = false,
  });

  final ChatReply reply;
  final bool isMine;
  final bool vkLightMine;

  @override
  Widget build(BuildContext context) {
    final useLightOverlay = isMine && !vkLightMine;
    final bg = useLightOverlay
        ? Colors.white.withValues(alpha: 0.16)
        : (vkLightMine
              ? Colors.black.withValues(alpha: 0.06)
              : Z.primarySoft.withValues(alpha: 0.7));
    final bar = useLightOverlay ? Z.onPrimary : Z.primary;
    final nameColor = useLightOverlay
        ? Z.onPrimary
        : (vkLightMine ? Z.primary : Z.onPrimarySoft);
    final textColor = useLightOverlay
        ? Z.onPrimary.withValues(alpha: 0.85)
        : Z.ink2;

    return Container(
      padding: const EdgeInsets.fromLTRB(9, 6, 10, 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: bar, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            reply.senderName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Z.text(11.5, w: FontWeight.w800, color: nameColor),
          ),
          const SizedBox(height: 1),
          Text(
            reply.previewLabel,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Z.text(12, w: FontWeight.w600, color: textColor),
          ),
        ],
      ),
    );
  }
}

class _BubbleMedia extends StatelessWidget {
  const _BubbleMedia({
    required this.url,
    required this.heroTag,
    required this.isGif,
  });

  final String url;
  final String heroTag;
  final bool isGif;

  @override
  Widget build(BuildContext context) {
    // В двухпанельном режиме ширина ограничена панелью, а не экраном —
    // поэтому считаем размер от фактических constraints, а не от MediaQuery.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth * 0.62, 230.0);
        final height = width * 0.82;

        return GestureDetector(
          onTap: () => showPhotoViewer(context, url: url, heroTag: heroTag),
          child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Hero(
              tag: heroTag,
              child: CachedNetworkImage(
                imageUrl: url,
                width: width,
                height: height,
                fit: BoxFit.cover,
                placeholder: (_, _) =>
                    ShimmerBox(width: width, height: height, radius: 0),
                errorWidget: (_, _, _) => SizedBox(
                  width: width,
                  height: height,
                  child: ColoredBox(
                    color: Z.surface2,
                    child: Icon(Icons.broken_image_outlined, color: Z.ink3),
                  ),
                ),
              ),
            ),
            if (isGif)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'GIF',
                    style: Z.text(10, w: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
          ),
        );
      },
    );
  }
}

class _RoomEmptyState extends StatelessWidget {
  const _RoomEmptyState({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ZIconTile(icon: Icons.waving_hand_outlined, size: 48),
            const SizedBox(height: 14),
            Text(
              'Say hi to $name',
              textAlign: TextAlign.center,
              style: Z.text(14, w: FontWeight.w700, color: Z.ink2),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.replyTo,
    required this.replyAuthorName,
    required this.gifPreviewUrl,
    required this.imageBytes,
    required this.uploading,
    required this.sending,
    required this.canSend,
    required this.onCancelReply,
    required this.onClearAttachment,
    required this.onPickPhoto,
    required this.onPickGif,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ChatMessage? replyTo;
  final String? replyAuthorName;
  final String? gifPreviewUrl;
  final Uint8List? imageBytes;
  final bool uploading;
  final bool sending;
  final bool canSend;
  final VoidCallback onCancelReply;
  final VoidCallback onClearAttachment;
  final VoidCallback onPickPhoto;
  final VoidCallback onPickGif;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final hasAttachment =
        gifPreviewUrl != null || imageBytes != null || uploading;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: (replyTo == null && !hasAttachment)
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (replyTo != null)
                          _ReplyBanner(
                            authorName: replyAuthorName ?? '',
                            preview: replyTo!.previewLabel,
                            onCancel: onCancelReply,
                          ),
                        if (replyTo != null && hasAttachment)
                          const SizedBox(height: 8),
                        if (hasAttachment)
                          _AttachmentPreview(
                            gifUrl: gifPreviewUrl,
                            imageBytes: imageBytes,
                            uploading: uploading,
                            onRemove: onClearAttachment,
                          ),
                      ],
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ZIconButton(
                  icon: Icons.image_outlined,
                  tone: imageBytes != null ? ZTone.soft : ZTone.plain,
                  size: 44,
                  iconSize: 20,
                  onTap: onPickPhoto,
                ),
                const SizedBox(width: 6),
                ZIconButton(
                  icon: Icons.gif_box_outlined,
                  tone: gifPreviewUrl != null ? ZTone.soft : ZTone.plain,
                  size: 44,
                  iconSize: 20,
                  onTap: onPickGif,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ZBlock(
                    radius: Z.isVk ? Z.radiusField : 24,
                    lip: Z.isVk ? 0 : 3,
                    fill: Z.isVk ? Z.surface2 : null,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend(),
                      style: Z.text(14.5, w: FontWeight.w600),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Message',
                        hintStyle: Z.text(
                          14.5,
                          w: FontWeight.w600,
                          color: Z.ink3,
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          vertical: Z.isVk ? 14 : 13,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Opacity(
                  opacity: canSend ? 1 : 0.45,
                  child: ZBlock(
                    radius: 999,
                    lip: Z.isVk ? 0 : 2,
                    fill: canSend ? Z.primary : Z.surface2,
                    onTap: canSend ? onSend : null,
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Center(
                        child: sending
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Z.onPrimary,
                                ),
                              )
                            : Icon(
                                Icons.arrow_upward_rounded,
                                size: 22,
                                color: canSend ? Z.onPrimary : Z.ink3,
                              ),
                      ),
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

class _ReplyBanner extends StatelessWidget {
  const _ReplyBanner({
    required this.authorName,
    required this.preview,
    required this.onCancel,
  });

  final String authorName;
  final String preview;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 18,
      lip: 2,
      fill: Z.primarySoft,
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      child: Row(
        children: [
          Icon(Icons.reply_rounded, size: 17, color: Z.onPrimarySoft),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Replying to $authorName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(
                    11.5,
                    w: FontWeight.w800,
                    color: Z.onPrimarySoft,
                  ),
                ),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                ),
              ],
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onCancel,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: Z.onPrimarySoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({
    this.gifUrl,
    this.imageBytes,
    required this.uploading,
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
        Container(
          width: 92,
          height: 92,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Z.outline, width: 2),
          ),
          child: imageBytes != null
              ? Image.memory(imageBytes!, fit: BoxFit.cover)
              : (gifUrl != null
                    ? CachedNetworkImage(
                        imageUrl: gifUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => const ShimmerBox(radius: 0),
                        errorWidget: (_, _, _) => ColoredBox(
                          color: Z.surface2,
                          child: Icon(Icons.gif_box_outlined, color: Z.ink3),
                        ),
                      )
                    : const ShimmerBox(radius: 0)),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: Z.inverse,
                shape: BoxShape.circle,
                border: Border.all(color: Z.surface, width: 1.5),
              ),
              child: Icon(Icons.close_rounded, size: 13, color: Z.onInverse),
            ),
          ),
        ),
        if (uploading)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black45,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MessageActionsSheet extends StatelessWidget {
  const _MessageActionsSheet({required this.canCopy, required this.canDelete});

  final bool canCopy;
  final bool canDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ZBlock(
          radius: 26,
          fill: Z.bg,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: Z.outline.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              _ActionSheetRow(
                icon: Icons.reply_rounded,
                label: context.l10n.reply,
                onTap: () => Navigator.pop(context, 'reply'),
              ),
              if (canCopy) ...[
                const SizedBox(height: 8),
                _ActionSheetRow(
                  icon: Icons.copy_rounded,
                  label: context.l10n.copyText,
                  onTap: () => Navigator.pop(context, 'copy'),
                ),
              ],
              if (canDelete) ...[
                const SizedBox(height: 8),
                _ActionSheetRow(
                  icon: Icons.delete_outline_rounded,
                  label: context.l10n.deleteMessage,
                  danger: true,
                  onTap: () => Navigator.pop(context, 'delete'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionSheetRow extends StatelessWidget {
  const _ActionSheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 18,
      lip: 2,
      fill: danger ? Z.secondarySoft : Z.surface,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: danger ? Z.danger : Z.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: Z.text(
                14.5,
                w: FontWeight.w800,
                color: danger ? Z.danger : Z.ink,
              ),
            ),
          ),
          const ZChevron(),
        ],
      ),
    );
  }
}

Future<ImageSource?> _showPhotoSourceSheet(BuildContext context) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.transparent,
    constraints: ZLayout.sheetConstraints(context),
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ZBlock(
          radius: 26,
          fill: Z.bg,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Z.outline.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(context.l10n.sendPhotoTitle, style: Z.display(20)),
              const SizedBox(height: 12),
              _ActionSheetRow(
                icon: Icons.photo_library_outlined,
                label: context.l10n.gallery,
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              const SizedBox(height: 8),
              _ActionSheetRow(
                icon: Icons.photo_camera_outlined,
                label: context.l10n.camera,
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
