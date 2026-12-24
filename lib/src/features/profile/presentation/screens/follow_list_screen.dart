import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/follow_list_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_widgets.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/widgets/zest_shimmer.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class FollowListScreen extends StatefulWidget {
  const FollowListScreen({
    super.key,
    required this.targetUid,
    required this.title,
    required this.initialType,
  });

  final String targetUid;
  final String title;
  final FollowListType initialType;

  static Future<void> open(
    BuildContext context, {
    required String targetUid,
    required String title,
    required FollowListType initialType,
  }) {
    if (targetUid.trim().isEmpty) return Future<void>.value();
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FollowListScreen(
          targetUid: targetUid.trim(),
          title: title,
          initialType: initialType,
        ),
      ),
    );
  }

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  late int _tabIndex;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialType == FollowListType.followers ? 0 : 1;
  }

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: Z.canvas,
      // В скине VK системная зона сверху не резервируется — ZHeader сам
      // добавляет отступ под статус-бар.
      body: ZLayout.singlePane(
        context,
        ZSafeArea(
          bottom: false,
          child: Column(
          children: [
            ZHeader(title: widget.title, showBack: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _FollowTabPill(
                      label: context.l10n.followers,
                      selected: _tabIndex == 0,
                      onTap: () => setState(() => _tabIndex = 0),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FollowTabPill(
                      label: context.l10n.following,
                      selected: _tabIndex == 1,
                      onTap: () => setState(() => _tabIndex = 1),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  _FollowListTab(
                    targetUid: widget.targetUid,
                    currentUid: currentUid,
                    type: FollowListType.followers,
                  ),
                  _FollowListTab(
                    targetUid: widget.targetUid,
                    currentUid: currentUid,
                    type: FollowListType.following,
                  ),
                ],
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _FollowTabPill extends StatelessWidget {
  const _FollowTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 999,
      lip: selected ? 3 : 1,
      fill: selected ? Z.inverse : Z.surface,
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Center(
          child: Text(
            label,
            style: Z.text(
              14,
              w: FontWeight.w800,
              color: selected ? Z.onInverse : Z.ink2,
            ),
          ),
        ),
      ),
    );
  }
}

class _FollowListTab extends StatelessWidget {
  const _FollowListTab({
    required this.targetUid,
    required this.currentUid,
    required this.type,
  });

  final String targetUid;
  final String currentUid;
  final FollowListType type;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<FollowListBloc>(
      create: (context) => FollowListBloc(
        targetUid: targetUid,
        currentUid: currentUid,
        type: type,
        followRepository: context.read<FollowRepository>(),
      )..add(const FollowListStarted()),
      child: _FollowListBody(currentUid: currentUid, type: type),
    );
  }
}

class _FollowListBody extends StatefulWidget {
  const _FollowListBody({required this.currentUid, required this.type});

  final String currentUid;
  final FollowListType type;

  @override
  State<_FollowListBody> createState() => _FollowListBodyState();
}

class _FollowListBodyState extends State<_FollowListBody> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 240) {
      context.read<FollowListBloc>().add(const FollowListLoadMoreRequested());
    }
  }

  Future<void> _onRefresh() async {
    final bloc = context.read<FollowListBloc>();
    bloc.add(const FollowListStarted());
    try {
      await bloc.stream.firstWhere(
        (s) =>
            s.status == FollowListStatus.loaded ||
            s.status == FollowListStatus.failure,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<FollowListBloc, FollowListState>(
      listenWhen: (prev, curr) =>
          curr.actionError != null && curr.actionError != prev.actionError,
      listener: (context, state) {
        ZSnackBar.error(context, state.actionError!);
      },
      builder: (context, state) {
        if (state.status == FollowListStatus.loading ||
            state.status == FollowListStatus.initial) {
          return const ZListSkeleton();
        }

        if (state.status == FollowListStatus.failure) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.errorMessage ?? 'Xatolik yuz berdi',
                    textAlign: TextAlign.center,
                    style: Z.text(13.5, color: Z.ink2),
                  ),
                  const SizedBox(height: 12),
                  ZButton(
                    label: context.l10n.retry,
                    tone: ZTone.primary,
                    small: true,
                    block: false,
                    onTap: () => context.read<FollowListBloc>().add(
                      const FollowListStarted(),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (state.users.isEmpty) {
          final emptyText = widget.type == FollowListType.followers
              ? 'Hali obunachilar yo‘q'
              : 'Hali hech kimga obuna bo‘linmagan';
          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                Center(
                  child: Text(
                    emptyText,
                    style: Z.text(14, w: FontWeight.w600, color: Z.ink2),
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _onRefresh,
          child: ListView.separated(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            itemCount: state.users.length + (state.isLoadingMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              if (index >= state.users.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: ZShimmer(child: ZUserRowSkeleton()),
                );
              }

              final user = state.users[index];
              final isMe = user.uid == widget.currentUid;
              final isFollowing = state.followingUids.contains(user.uid);
              final isPending = state.pendingUids.contains(user.uid);

              return _FollowUserRow(
                user: user,
                tone: index,
                isMe: isMe,
                isFollowing: isFollowing,
                isPending: isPending,
                onTap: () => UserProfileScreen.open(context, uid: user.uid),
                onToggleFollow: () => context.read<FollowListBloc>().add(
                  FollowListUserFollowToggled(user.uid),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _FollowUserRow extends StatelessWidget {
  const _FollowUserRow({
    required this.user,
    required this.tone,
    required this.isMe,
    required this.isFollowing,
    required this.isPending,
    required this.onTap,
    required this.onToggleFollow,
  });

  final UserModel user;
  final int tone;
  final bool isMe;
  final bool isFollowing;
  final bool isPending;
  final VoidCallback onTap;
  final VoidCallback onToggleFollow;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 22,
      lip: 3,
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          ProfileUserAvatar(photoUrl: user.photoUrl, size: 46, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(14.5, w: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  user.handle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                ),
              ],
            ),
          ),
          if (!isMe) ...[
            const SizedBox(width: 10),
            Opacity(
              opacity: isPending ? 0.65 : 1,
              child: ZButton(
                label: isFollowing ? context.l10n.following : context.l10n.follow,
                tone: isFollowing ? ZTone.plain : ZTone.primary,
                small: true,
                block: false,
                onTap: isPending ? null : onToggleFollow,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
