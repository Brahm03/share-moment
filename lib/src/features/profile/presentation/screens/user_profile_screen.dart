import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/user_profile_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/screens/follow_list_screen.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_music_status.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_widgets.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/widgets/zest_shimmer.dart';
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

class _UserProfileView extends StatefulWidget {
  const _UserProfileView();

  @override
  State<_UserProfileView> createState() => _UserProfileViewState();
}

class _UserProfileViewState extends State<_UserProfileView> {
  /// Высота баннера (обложки). Сворачивается в компактный AppBar при скролле.
  static const double _bannerHeight = 200;
  static const double _expandedHeight = _bannerHeight + kProfileAvatarSize / 2;

  final ScrollController _scroll = ScrollController();

  /// true, когда баннер свернулся в компактный AppBar.
  final ValueNotifier<bool> _collapsed = ValueNotifier<bool>(false);

  /// Прогресс сворачивания: 0 — развёрнут, 1 — компактный AppBar.
  final ValueNotifier<double> _collapseProgress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _collapsed.dispose();
    _collapseProgress.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final topInset = MediaQuery.maybeOf(context)?.padding.top ?? 0;
    final collapseRange = _expandedHeight - kToolbarHeight - topInset;
    final progress = collapseRange <= 0
        ? 1.0
        : (_scroll.offset / collapseRange).clamp(0.0, 1.0);
    _collapseProgress.value = progress;

    final isCollapsed = progress > 0.95;
    if (isCollapsed != _collapsed.value) {
      _collapsed.value = isCollapsed;
    }
  }

  void _openMoment(MomentPost post) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => MomentPostDetailScreen(posts: [post])),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.canvas,
      body: BlocConsumer<UserProfileBloc, UserProfileState>(
        listenWhen: (prev, curr) =>
            curr.actionError != null && curr.actionError != prev.actionError,
        listener: (context, state) {
          ZSnackBar.error(context, state.actionError!);
        },
        builder: (context, state) {
          final user = state.user;

          if (state.status == UserProfileStatus.loading ||
              state.status == UserProfileStatus.initial) {
            return const ZPage(
              children: [
                ZHeader(title: 'Profile', showBack: true),
                ZProfileSkeleton(),
              ],
            );
          }

          if (state.status == UserProfileStatus.notFound || user == null) {
            return ZPage(
              children: [
                const ZHeader(title: 'Profile', showBack: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
                  child: ZBlock(
                    radius: 24,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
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
                ),
              ],
            );
          }

          if (state.status == UserProfileStatus.failure) {
            return ZPage(
              children: [
                const ZHeader(title: 'Profile', showBack: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
                  child: Text(
                    state.errorMessage ?? 'Profilni yuklab bo‘lmadi',
                    style: Z.text(13.5, color: Z.danger, w: FontWeight.w700),
                  ),
                ),
              ],
            );
          }

          final dockInset = ZDockInset.of(context);
          const physics = AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          );

          final headerSlivers = <Widget>[
            ProfileSliverAppBar(
              displayName: user.displayName,
              bannerUrl: user.bannerUrl,
              bannerColor: user.bannerColor,
              photoUrl: user.photoUrl,
              collapsed: _collapsed,
              collapseProgress: _collapseProgress,
              leading: Center(
                child: ProfileAppBarBadge(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Назад',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
              actions: [
                ProfileAppBarBadge(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Поделиться',
                  onTap: () => shareProfile(
                    context,
                    displayName: user.displayName,
                    handle: user.handle,
                  ),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: ProfileIdentityHeader(
                displayName: user.displayName,
                email: user.email,
                bio: user.bio,
              ),
            ),
            // Трек-статус профиля — только для чтения (чужой профиль).
            SliverToBoxAdapter(
              child: ProfileMusicStatus(music: user.statusMusic, editable: false),
            ),
            if (!state.isOwnProfile)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    Z.isVk ? 16 : 20,
                    14,
                    Z.isVk ? 16 : 20,
                    0,
                  ),
                  child: Opacity(
                    opacity: state.isFollowActionLoading ? 0.7 : 1,
                    child: ZButton(
                      label: state.isFollowing ? 'Following' : 'Follow',
                      icon: state.isFollowing
                          ? Icons.check_rounded
                          : Icons.person_add_alt_1_outlined,
                      tone: state.isFollowing ? ZTone.plain : ZTone.primary,
                      onTap: state.isFollowActionLoading
                          ? null
                          : () => context.read<UserProfileBloc>().add(
                              const UserProfileFollowToggled(),
                            ),
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: ProfileStatsRow(
                uploads: '${state.displayUploadsCount}',
                followers: formatProfileCount(state.displayFollowersCount),
                following: formatProfileCount(state.displayFollowingCount),
                onFollowersTap: () => FollowListScreen.open(
                  context,
                  targetUid: user.uid,
                  title: user.displayName,
                  initialType: FollowListType.followers,
                ),
                onFollowingTap: () => FollowListScreen.open(
                  context,
                  targetUid: user.uid,
                  title: user.displayName,
                  initialType: FollowListType.following,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ProfileAnalyticsCard(
                authorUid: user.uid,
                momentsLabel: '${state.displayUploadsCount}',
                totalViewsInitial: formatProfileCount(user.totalViews),
              ),
            ),
          ];

          final bodySlivers = <Widget>[
            SliverToBoxAdapter(
              child: ProfileMomentsHeader(count: state.moments.length),
            ),
            if (state.moments.isEmpty)
              const SliverToBoxAdapter(child: ProfileEmptyMoments())
            else
              ProfileMomentsGrid(
                moments: state.moments,
                onOpen: (index) => _openMoment(state.moments[index].post),
              ),
            SliverToBoxAdapter(child: SizedBox(height: 28 + dockInset)),
          ];

          // Дуальный экран: профиль слева, моменты справа — ничего не пересекает
          // физический шарнир.
          if (ZLayout.hasHinge(context)) {
            return ZTwoPane(
              tabletStartWidth: 420,
              startPane: CustomScrollView(
                controller: _scroll,
                physics: physics,
                slivers: headerSlivers,
              ),
              endPane: CustomScrollView(physics: physics, slivers: bodySlivers),
            );
          }

          final scrollView = CustomScrollView(
            controller: _scroll,
            physics: physics,
            slivers: [...headerSlivers, ...bodySlivers],
          );

          if (ZLayout.isTablet(context)) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: scrollView,
              ),
            );
          }

          return scrollView;
        },
      ),
    );
  }
}
