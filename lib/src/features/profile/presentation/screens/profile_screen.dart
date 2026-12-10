import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/notification/presentation/screens/notifications_screen.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/screens/follow_list_screen.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_widgets.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/src/features/share_moment/presentation/screens/share_moment_screen.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, User?>(
      (bloc) => bloc.state is AuthAuthenticated
          ? (bloc.state as AuthAuthenticated).user
          : FirebaseAuth.instance.currentUser,
    );
    final providers = user.linkedProviders;

    void openMoment(List<MomentPost> posts, int index) =>
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MomentPostDetailScreen(posts: posts, initialIndex: index),
          ),
        );

    Future<void> deleteMoment(ProfileMomentItem moment) async {
      final uid = user?.uid;
      if (uid == null || moment.id.isEmpty) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Z.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Z.ink, width: 2),
          ),
          title: Text('Удалить момент?', style: Z.text(16, w: FontWeight.w800)),
          content: Text(
            'Пост исчезнет из вашего профиля и из общей ленты.',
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
                'Удалить',
                style: Z.text(13.5, w: FontWeight.w800, color: Z.danger),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      try {
        await context.read<MomentRepository>().deleteMomentPost(
          uid: uid,
          postId: moment.id,
          fileUrl: moment.imageUrl,
        );
      } catch (e) {
        if (context.mounted) {
          ZSnackBar.error(context, 'Не удалось удалить: $e');
        }
      }
    }

    Future<void> editMoment(ProfileMomentItem moment) async {
      if (moment.id.isEmpty) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ShareMomentScreen(editing: moment.post),
        ),
      );
    }

    Future<void> showMomentActions(ProfileMomentItem moment) async {
      final action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _MomentActionsSheet(isPrivate: moment.post.isPrivate),
      );
      if (action == null || !context.mounted) return;
      if (action == 'edit') {
        await editMoment(moment);
      } else if (action == 'delete') {
        await deleteMoment(moment);
      }
    }

    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state.status == ProfileStatus.failure &&
            state.errorMessage != null) {
          ZSnackBar.error(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        final p = state.data;
        NativeBridgeService.getNativeGreeting(
          p.displayName,
          int.tryParse(p.followers) ?? 0,
          int.tryParse(p.following) ?? 0,
          p.uploads,
          int.tryParse(p.totalViews) ?? 0,
        );
        final displayName = p.displayName.isNotEmpty
            ? p.displayName
            : user.displayNameOrFallback;
        final handle = p.handle.isNotEmpty ? p.handle : user.handle;
        final badgeLabel = p.bio.trim().isEmpty ? handle : '$handle · ${p.bio}';
        final email = p.email ?? user?.email;
        final photoUrl = p.photoUrl ?? user?.photoURL;
        final currentUid = p.uid.isNotEmpty ? p.uid : (user?.uid ?? '');

        return ZPage(
          children: [
            ZHeader(
              title: 'Profile',
              large: true,
              actions: [
                const ZIconButton(icon: Icons.search),
                ZIconButton(
                  icon: Icons.notifications_none,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: ZBlock(
                radius: 28,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(height: 74, color: Z.primary),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Row(
                            children: [
                              ZIconButton(
                                icon: Icons.edit_outlined,
                                size: 34,
                                iconSize: 16,
                                onTap: () => showEditProfileSheet(
                                  context,
                                  currentName: displayName,
                                  currentBio: p.bio,
                                  onSave: (name, bio) =>
                                      context.read<ProfileBloc>().add(
                                        ProfileUpdated(
                                          displayName: name,
                                          bio: bio,
                                        ),
                                      ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const ZIconButton(
                                icon: Icons.share_outlined,
                                size: 34,
                                iconSize: 16,
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 14,
                          top: 34,
                          child: ProfileBigAvatar(photoUrl: photoUrl),
                        ),
                      ],
                    ),
                    const SizedBox(height: 52),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Z.display(28),
                          ),
                          if (email != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Z.text(
                                12.5,
                                w: FontWeight.w600,
                                color: Z.ink2,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          ZBadge(
                            badgeLabel,
                            fill: Z.primarySoft,
                            color: Z.onPrimarySoft,
                            size: 11.5,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ProfileStatTile(
                                  '${p.uploads}',
                                  'Uploads',
                                  Z.primarySoft,
                                  Z.onPrimarySoft,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ProfileStatTile(
                                  p.followers,
                                  'Followers',
                                  Z.secondarySoft,
                                  Z.onSecondarySoft,
                                  onTap: () => FollowListScreen.open(
                                    context,
                                    targetUid: currentUid,
                                    title: displayName,
                                    initialType: FollowListType.followers,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ProfileStatTile(
                                  p.following,
                                  'Following',
                                  Z.tertiarySoft,
                                  Z.onTertiarySoft,
                                  onTap: () => FollowListScreen.open(
                                    context,
                                    targetUid: currentUid,
                                    title: displayName,
                                    initialType: FollowListType.following,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                children: [
                  ProfileMetricRow(
                    Icons.auto_awesome,
                    ZTone.primary,
                    'Published Moments',
                    '${p.uploads}',
                  ),
                  const ZDash(),
                  ProfileTotalViewsRow(
                    authorUid: p.uid,
                    initialLabel: p.totalViews,
                  ),
                  const ZDash(),
                  ProfileMetricRow(
                    Icons.show_chart,
                    ZTone.tertiary,
                    'Engagement Rate',
                    p.engagementRate,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: p.moments.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Здесь появятся ваши моменты.',
                        style: Z.text(13, color: Z.ink2),
                      ),
                    )
                  : GridView.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.66,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (final (index, m) in p.moments.indexed)
                          GestureDetector(
                            onLongPress: m.id.isEmpty
                                ? null
                                : () => showMomentActions(m),
                            child: ZBlock(
                              radius: 22,
                              padding: const EdgeInsets.all(5),
                              onTap: () => openMoment(
                                p.moments.map((e) => e.post).toList(),
                                index,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: ZMedia(
                                      aspect: 1,
                                      tone: m.tone,
                                      icon: m.icon,
                                      radius: 16,
                                      child: m.imageUrl == null
                                          ? null
                                          : Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                Padding(
                                                  padding: const EdgeInsets.all(
                                                    2,
                                                  ),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    child: Image.network(
                                                      m.imageUrl!,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, error, _) {
                                                        debugPrint(
                                                          'Profile moment image failed: '
                                                          'post=${m.id}, error=$error',
                                                        );
                                                        return const SizedBox.shrink();
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                if (m.post.isPrivate)
                                                  Positioned(
                                                    top: 6,
                                                    right: 6,
                                                    child: Container(
                                                      width: 24,
                                                      height: 24,
                                                      decoration: BoxDecoration(
                                                        color: Z.ink,
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: Z.surface,
                                                          width: 1.5,
                                                        ),
                                                      ),
                                                      child: const Icon(
                                                        Icons
                                                            .lock_outline_rounded,
                                                        size: 13,
                                                        color: Z.onPrimary,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      4,
                                      8,
                                      4,
                                      0,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Z.display(13),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          m.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Z.text(
                                            10,
                                            w: FontWeight.w600,
                                            color: Z.ink2,
                                          ),
                                        ),
                                      ],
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
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
              child: Text('Linked Accounts', style: Z.display(24)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                children: [
                  if (providers.isEmpty)
                    const ProfileLinkedRow(
                      0,
                      Icons.person_outline,
                      'No linked providers',
                    )
                  else
                    for (int i = 0; i < providers.length; i++) ...[
                      if (i > 0) const ZDash(),
                      ProfileLinkedRow(
                        providers[i].tone,
                        providers[i].icon,
                        providers[i].subtitle,
                      ),
                    ],
                ],
              ),
            ),
            if (p.activities.isNotEmpty || p.events.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
                child: Text('Recent Activity History', style: Z.display(24)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  children: [
                    for (int i = 0; i < p.activities.length; i++) ...[
                      if (i > 0) const ZDash(),
                      ProfileActivityRow(p.activities[i]),
                    ],
                    if (p.activities.isNotEmpty && p.events.isNotEmpty)
                      const ZDash(),
                    for (int i = 0; i < p.events.length; i++) ...[
                      if (i > 0) const ZDash(),
                      ProfileEventRow(p.events[i]),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 70),
          ],
        );
      },
    );
  }
}

/// Нижний лист с действиями над собственным моментом: редактировать / удалить.
class _MomentActionsSheet extends StatelessWidget {
  const _MomentActionsSheet({required this.isPrivate});

  final bool isPrivate;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ZBlock(
          radius: 26,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Z.ink.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              _SheetAction(
                icon: Icons.edit_outlined,
                label: 'Редактировать момент',
                subtitle: 'Фото, описание, музыка, хештеги и приватность',
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              const SizedBox(height: 8),
              _SheetAction(
                icon: Icons.delete_outline_rounded,
                label: 'Удалить момент',
                subtitle: isPrivate
                    ? 'Приватный момент исчезнет только из профиля'
                    : 'Пост исчезнет из профиля и из общей ленты',
                danger: true,
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final bg = danger ? Z.secondarySoft : Z.primarySoft;
    final fg = danger ? Z.onSecondarySoft : Z.onPrimarySoft;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: fg, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Z.text(
                        15,
                        w: FontWeight.w800,
                        color: danger ? Z.danger : Z.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Z.ink3, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
