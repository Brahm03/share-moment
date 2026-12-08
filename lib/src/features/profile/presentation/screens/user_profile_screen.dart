import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/user_profile_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/screens/follow_list_screen.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_widgets.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key, required this.targetUid});

  final String targetUid;

  static Future<void> open(BuildContext context, {required String uid}) {
    if (uid.trim().isEmpty) return Future<void>.value();
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfileScreen(targetUid: uid.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return BlocProvider<UserProfileBloc>(
      create: (context) => UserProfileBloc(
        targetUid: targetUid,
        currentUid: currentUid,
        userFirestoreService: context.read<UserFirestoreService>(),
        momentRepository: context.read<MomentRepository>(),
        followRepository: context.read<FollowRepository>(),
      )..add(const UserProfileStarted()),
      child: const _UserProfileView(),
    );
  }
}

class _UserProfileView extends StatelessWidget {
  const _UserProfileView();

  String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '$count';
  }

  @override
  Widget build(BuildContext context) {
    void openMoment(MomentPost post) => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MomentPostDetailScreen(posts: [post]),
      ),
    );

    return Scaffold(
      backgroundColor: Z.bg,
      body: BlocConsumer<UserProfileBloc, UserProfileState>(
        listenWhen: (prev, curr) =>
            curr.actionError != null && curr.actionError != prev.actionError,
        listener: (context, state) {
          ZSnackBar.error(context, state.actionError!);
        },
        builder: (context, state) {
          final user = state.user;

          return ZPage(
            children: [
              ZHeader(
                title: user?.handle ?? 'Profile',
                showBack: true,
                actions: const [
                  ZIconButton(icon: Icons.share_outlined),
                ],
              ),
              if (state.status == UserProfileStatus.loading ||
                  state.status == UserProfileStatus.initial)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 80),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.status == UserProfileStatus.notFound ||
                  user == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
                  child: ZBlock(
                    radius: 24,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.person_off_outlined,
                          size: 40,
                          color: Z.ink2,
                        ),
                        const SizedBox(height: 10),
                        Text('User not found', style: Z.display(20)),
                        const SizedBox(height: 6),
                        Text(
                          'Bu profil mavjud emas yoki o‘chirilgan.',
                          textAlign: TextAlign.center,
                          style: Z.text(13, color: Z.ink2),
                        ),
                      ],
                    ),
                  ),
                )
              else if (state.status == UserProfileStatus.failure)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
                  child: Text(
                    state.errorMessage ?? 'Profilni yuklab bo‘lmadi',
                    style: Z.text(13.5, color: Z.danger, w: FontWeight.w700),
                  ),
                )
              else ...[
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
                            Container(height: 74, color: Z.secondary),
                            Positioned(
                              left: 14,
                              top: 34,
                              child: ProfileBigAvatar(photoUrl: user.photoUrl),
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
                                user.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Z.display(28),
                              ),
                              const SizedBox(height: 8),
                              ZBadge(
                                user.bio.trim().isEmpty
                                    ? user.handle
                                    : '${user.handle} · ${user.bio}',
                                fill: Z.primarySoft,
                                color: Z.onPrimarySoft,
                                size: 11.5,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: ProfileStatTile(
                                      '${state.displayUploadsCount}',
                                      'Uploads',
                                      Z.primarySoft,
                                      Z.onPrimarySoft,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ProfileStatTile(
                                      _formatCount(state.displayFollowersCount),
                                      'Followers',
                                      Z.secondarySoft,
                                      Z.onSecondarySoft,
                                      onTap: () => FollowListScreen.open(
                                        context,
                                        targetUid: user.uid,
                                        title: user.displayName,
                                        initialType: FollowListType.followers,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ProfileStatTile(
                                      _formatCount(state.displayFollowingCount),
                                      'Following',
                                      Z.tertiarySoft,
                                      Z.onTertiarySoft,
                                      onTap: () => FollowListScreen.open(
                                        context,
                                        targetUid: user.uid,
                                        title: user.displayName,
                                        initialType: FollowListType.following,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!state.isOwnProfile) ...[
                                const SizedBox(height: 14),
                                Opacity(
                                  opacity:
                                      state.isFollowActionLoading ? 0.7 : 1,
                                  child: ZButton(
                                    label: state.isFollowing
                                        ? 'Following'
                                        : 'Follow',
                                    icon: state.isFollowing
                                        ? Icons.check_rounded
                                        : Icons.person_add_alt_1_outlined,
                                    tone: state.isFollowing
                                        ? ZTone.plain
                                        : ZTone.primary,
                                    onTap: state.isFollowActionLoading
                                        ? null
                                        : () => context
                                            .read<UserProfileBloc>()
                                            .add(
                                              const UserProfileFollowToggled(),
                                            ),
                                  ),
                                ),
                              ],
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
                        '${state.displayUploadsCount}',
                      ),
                      const ZDash(),
                      ProfileMetricRow(
                        Icons.visibility_outlined,
                        ZTone.secondary,
                        'Total Views',
                        _formatCount(user.totalViews),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
                  child: Text('Moments', style: Z.display(22)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: state.moments.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 12,
                          ),
                          child: Text(
                            'Hali momentlar joylanmagan.',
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
                            for (final m in state.moments)
                              ZBlock(
                                radius: 22,
                                padding: const EdgeInsets.all(5),
                                onTap: () => openMoment(m.post),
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
                                          : Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.all(2),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    child: Image.network(
                                                      m.imageUrl!,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, _, _) =>
                                                          const SizedBox
                                                              .shrink(),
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
                          ],
                        ),
                ),
                const SizedBox(height: 24),
              ],
            ],
          );
        },
      ),
    );
  }
}