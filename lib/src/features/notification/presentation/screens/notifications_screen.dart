import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/notification/repository/notification_repository.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
import '../../../../../widgets/shimmer_box.dart';
import '../../../../../widgets/zest_shimmer.dart';
import '../../../../../widgets/zest_widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  late final NotificationRepository _repo =
      context.read<NotificationRepository>();
  late final Stream<List<AppNotification>> _stream =
      _repo.watchNotifications(_uid);

  Future<void> _openNotificationTarget(AppNotification item) async {
    final postId = (item.postId ?? '').trim();
    final isPostEvent = item.type == NotificationType.like ||
        item.type == NotificationType.comment ||
        item.type == NotificationType.share;

    if (isPostEvent && postId.isNotEmpty) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('overall')
            .doc(postId)
            .get();
        if (!mounted) return;
        final data = doc.data();
        if (doc.exists && data != null) {
          final post = MomentPost.fromMap(id: doc.id, map: data);
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MomentPostDetailScreen(posts: [post]),
            ),
          );
          return;
        }
        ZSnackBar.warning(context, context.l10n.notificationDeletedMoment);
      } catch (_) {
        if (mounted) {
          ZSnackBar.error(context, context.l10n.notificationOpenFailed);
        }
      }
      return;
    }

    if (item.actorUid.trim().isNotEmpty && mounted) {
      await UserProfileScreen.open(context, uid: item.actorUid.trim());
    }
  }

  String _timeAgo(AppLocalizations l10n, DateTime? dt) {
    if (dt == null) return l10n.justNowCap;
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return l10n.justNowCap;
    if (diff.inMinutes < 60) return l10n.minutesShortAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.hoursShortAgo(diff.inHours);
    if (diff.inDays < 7) return l10n.daysShortAgo(diff.inDays);
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
  }

  Widget _buildLeadingAvatar(AppNotification item, int index) {
    final vk = Z.isVk;
    if (item.type == NotificationType.security) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Z.tertiarySoft,
          shape: vk ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: vk ? BorderRadius.circular(12) : null,
          border: vk ? null : Border.all(color: Z.outline, width: 1.5),
        ),
        child: Icon(
          Icons.verified_user_outlined,
          size: 22,
          color: Z.onTertiarySoft,
        ),
      );
    }

    if (item.type == NotificationType.system) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Z.primarySoft,
          shape: vk ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: vk ? BorderRadius.circular(12) : null,
          border: vk ? null : Border.all(color: Z.outline, width: 1.5),
        ),
        child: Icon(
          Icons.campaign_rounded,
          size: 22,
          color: Z.onPrimarySoft,
        ),
      );
    }

    final photo = item.actorPhoto?.trim() ?? '';
    if (photo.isNotEmpty) {
      final radius = vk ? 12.0 : 22.0;
      final img = CachedNetworkImage(
        imageUrl: photo,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        placeholder: (_, _) => ShimmerBox(width: 44, height: 44, radius: radius),
        errorWidget: (_, _, _) => ZAvatar(size: 44, tone: index % 5),
      );
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: vk ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: vk ? BorderRadius.circular(12) : null,
          border: Border.all(
            color: vk ? Z.cardBorder : Z.outline,
            width: vk ? 0.8 : 1.5,
          ),
        ),
        child: vk
            ? ClipRRect(borderRadius: BorderRadius.circular(12), child: img)
            : ClipOval(child: img),
      );
    }

    return ZAvatar(size: 44, tone: index % 5);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.canvas,
      body: StreamBuilder<List<AppNotification>>(
        stream: _stream,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <AppNotification>[];
          final hasUnread = items.any((e) => !e.isRead);

          return ZLayout.singlePane(
            context,
            ZPage(
              children: [
              ZHeader(
                title: context.l10n.notificationsTitle,
                showBack: true,
                actions: [
                  if (hasUnread)
                    ZIconButton(
                      icon: Icons.done_all_rounded,
                      onTap: () => _repo.markAllAsRead(_uid),
                    ),
                ],
              ),
              if (snapshot.connectionState == ConnectionState.waiting &&
                  items.isEmpty)
                const ZCardListSkeleton()
              else if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                  child: ZBlock(
                    radius: 28,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 36,
                    ),
                    child: Center(
                      child: Text(
                        context.l10n.noNotificationsYet,
                        style: Z.text(14, w: FontWeight.w700, color: Z.ink2),
                      ),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: ZBlock(
                    radius: Z.isVk ? 18 : 28,
                    lip: Z.isVk ? 0 : 4,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (int i = 0; i < items.length; i++) ...[
                          if (i > 0) const ZDash(),
                          _NotificationRow(
                            item: items[i],
                            avatar: _buildLeadingAvatar(items[i], i),
                            timeText: _timeAgo(context.l10n, items[i].createdAt),
                            onTap: () {
                              final item = items[i];
                              if (!item.isRead) {
                                _repo.markAsRead(_uid, item.id);
                              }
                              _openNotificationTarget(item);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.item,
    required this.avatar,
    required this.timeText,
    required this.onTap,
  });

  final AppNotification item;
  final Widget avatar;
  final String timeText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final postId = (item.postId ?? '').trim();
    final canNavigate = postId.isNotEmpty || item.actorUid.trim().isNotEmpty;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: item.isRead
            ? Colors.transparent
            : Z.secondarySoft.withValues(alpha: 0.35),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.actorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(14, w: FontWeight.w800),
                        ),
                      ),
                      if (!item.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(left: 6),
                          decoration: BoxDecoration(
                            color: Z.onSecondarySoft,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$timeText · ${item.tag}',
                    style: Z.text(11, w: FontWeight.w600, color: Z.ink3),
                  ),
                ],
              ),
            ),
            if (canNavigate) ...[
              const SizedBox(width: 8),
              const ZChevron(),
            ],
          ],
        ),
      ),
    );
  }
}
