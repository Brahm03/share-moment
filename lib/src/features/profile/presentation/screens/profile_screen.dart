import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/notification/presentation/screens/notifications_screen.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_widgets.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/widgets/post_card.dart';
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

    // Удаляет пост из обеих коллекций Firestore (overall + users/{uid}/moments)
    // и сам файл из Appwrite. Стрим сам обновит сетку.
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
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Не удалось удалить: $e'),
                backgroundColor: Z.danger,
              ),
            );
        }
      }
    }

    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state.status == ProfileStatus.failure &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: Z.danger,
              ),
            );
        }
      },
      builder: (context, state) {
        final p = state.data;
        final displayName = p.displayName.isNotEmpty
            ? p.displayName
            : user.displayNameOrFallback;
        final handle = p.handle.isNotEmpty ? p.handle : user.handle;
        final email = p.email ?? user?.email;
        final photoUrl = p.photoUrl ?? user?.photoURL;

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
                            '$handle · ${p.bio}',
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
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ProfileStatTile(
                                  p.following,
                                  'Following',
                                  Z.tertiarySoft,
                                  Z.onTertiarySoft,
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
                  ProfileMetricRow(
                    Icons.visibility_outlined,
                    ZTone.secondary,
                    'Total Views',
                    p.totalViews,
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
            PostCard(
              author: displayName,
              badge: 'Pinned',
              byline: '$handle · Creator',
              time: '4h',
              text: 'Testing out the new 4K upload feature on Setlog today. The compression quality is surprisingly crisp for quick field shares. Let me know what you think of the color grading!',
              icon: Icons.desktop_windows_outlined,
              reactions: '428 reactions',
              comments: '45 comments',
            ),
            PostCard(
              author: 'Maya Lin',
              byline: '@mayalin · Photographer',
              time: '1d',
              text: 'That golden hour lighting in your latest San Francisco clip is absolute perfection. What profile settings are you running on your mirrorless rig?',
              icon: Icons.play_circle_outline,
              reactions: '112 reactions',
              comments: '12 comments',
              avatarTone: 1,
            ),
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
                                : () => deleteMoment(m),
                            child: ZBlock(
                              radius: 22,
                              padding: const EdgeInsets.all(5),
                              onTap: () => openMoment(
                                p.moments.map((e) => e.post).toList(),
                                index,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ZMedia(
                                    aspect: 1,
                                    tone: m.tone,
                                    icon: m.icon,
                                    radius: 16,
                                    child: m.imageUrl == null
                                        ? null
                                        : Padding(
                                            padding: const EdgeInsets.all(2),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(14),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
              child: Text('Recent Activity History', style: Z.display(24)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                children: [
                  for (final act in p.activities) ProfileActivityRow(act),
                  const ZDash(),
                  for (final ev in p.events) ProfileEventRow(ev),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}
