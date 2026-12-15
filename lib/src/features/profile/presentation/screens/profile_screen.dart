import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/ad_service.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/notification/presentation/widgets/notification_bell_button.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/screens/follow_list_screen.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_music_status.dart';
import 'package:share_moment/src/features/profile/presentation/widget/profile_widgets.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/src/features/settings/presentation/screens/settings_screen.dart';
import 'package:share_moment/src/features/share_moment/presentation/screens/share_moment_screen.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.refreshSignal});

  /// Внешний сигнал (повторный тап по вкладке «Profile»): обновить данные
  /// профиля и прокрутить страницу вверх.
  final Listenable? refreshSignal;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Высота видимой части баннера (фото/градиента). При скролле вверх он
  /// сворачивается в компактный закреплённый AppBar.
  static const double _bannerHeight = 200;

  /// Полная высота AppBar: баннер плюс половина аватара, чтобы аватар
  /// наполовину перекрывал нижнюю границу баннера, оставаясь внутри шапки
  /// (иначе верхнюю половину аватара перекрывает сам баннер при отрисовке).
  static const double _expandedHeight = _bannerHeight + kProfileAvatarSize / 2;

  final ScrollController _scroll = ScrollController();

  /// true, когда баннер уже свернулся в компактный AppBar.
  final ValueNotifier<bool> _collapsed = ValueNotifier<bool>(false);

  /// Прогресс сворачивания баннера: 0 — развёрнут, 1 — компактный AppBar.
  /// Управляет плавным исчезновением аватара при скролле вверх.
  final ValueNotifier<double> _collapseProgress = ValueNotifier<double>(0);

  BannerAd? _bannerAd;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_onRefreshSignal);

    AdService.instance.showBannerAd(
      300,
      onAdLoaded: (ad) {
        _bannerAd = ad as BannerAd;
        setState(() {});
      },
    );
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onRefreshSignal);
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

  void _onRefreshSignal() {
    if (!mounted) return;
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
    context.read<ProfileBloc>().add(const ProfileStarted());
  }

  Future<void> _changeAvatar() => _pickAndUpload(isBanner: false);

  /// Открывает лист настройки обложки: загрузка фото либо выбор сплошного
  /// цвета. Значение уходит в Firestore и в нативный виджет.
  Future<void> _changeBanner() async {
    final data = context.read<ProfileBloc>().state.data;
    await showBannerSheet(
      context,
      bannerUrl: data.bannerUrl,
      bannerColor: data.bannerColor,
      onUploadPhoto: () => _pickAndUpload(isBanner: true),
      onColorSelected: (hex) {
        if (!mounted) return;
        context.read<ProfileBloc>().add(
          ProfileBannerColorUpdated(bannerColor: hex),
        );
        ZSnackBar.success(context, 'Цвет обложки обновлён');
      },
      onReset: () {
        if (!mounted) return;
        context.read<ProfileBloc>().add(const ProfileBannerCleared());
        ZSnackBar.success(context, 'Обложка сброшена');
      },
    );
  }

  /// Выбирает фото (галерея/камера), загружает его в хранилище (ImageKit) и
  /// сохраняет новый URL — аватара либо обложки — в Firestore.
  Future<void> _pickAndUpload({required bool isBanner}) async {
    final source = await showAvatarSourceSheet(context);
    if (source == null || !mounted) return;

    if (source == ImageSource.camera) {
      if (!await _ensurePermission(Permission.camera, 'камере')) return;
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (!await _ensurePermission(Permission.photos, 'галерее')) return;
    }

    try {
      final XFile? picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: isBanner ? 85 : 88,
        maxWidth: isBanner ? 1600 : 1024,
        maxHeight: isBanner ? 900 : 1024,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      final stored = await context.read<MomentRepository>().uploadPhoto(
        bytes: bytes,
        filename: picked.name.isEmpty
            ? (isBanner ? 'banner.jpg' : 'avatar.jpg')
            : picked.name,
        contentType: picked.mimeType,
      );
      if (!mounted) return;

      final bloc = context.read<ProfileBloc>();
      if (isBanner) {
        bloc.add(ProfileBannerUpdated(bannerUrl: stored.url));
        ZSnackBar.success(context, 'Обложка профиля обновлена');
      } else {
        bloc.add(ProfilePhotoUpdated(photoUrl: stored.url));
        ZSnackBar.success(context, 'Фото профиля обновлено');
      }
    } on PlatformException catch (e) {
      if (mounted) {
        ZSnackBar.error(
          context,
          'Не удалось получить фото: ${e.message ?? e.code}',
        );
      }
    } catch (e) {
      if (mounted) {
        ZSnackBar.error(context, 'Не удалось обновить фото: $e');
      }
    }
  }

  Future<bool> _ensurePermission(Permission permission, String label) async {
    if (kIsWeb) return true;

    var status = await permission.status;
    if (status.isGranted || status.isLimited) return true;

    status = await permission.request();
    if (status.isGranted || status.isLimited) return true;

    if (!mounted) return false;
    if (status.isPermanentlyDenied) {
      ZSnackBar.warning(context, 'Разрешите доступ к $label в настройках');
    } else {
      ZSnackBar.error(context, 'Доступ к $label не предоставлен');
    }
    return false;
  }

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
            side: BorderSide(color: Z.outline, width: 2),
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
          fileId: moment.post.fileId,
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
        final displayName = p.displayName.isNotEmpty
            ? p.displayName
            : user.displayNameOrFallback;
        final handle = p.handle.isNotEmpty ? p.handle : user.handle;
        final photoUrl = p.photoUrl ?? user?.photoURL;
        final currentUid = p.uid.isNotEmpty ? p.uid : (user?.uid ?? '');
        final dockInset = ZDockInset.of(context);

        void openEditProfile() {
          showEditProfileSheet(
            context,
            currentName: displayName,
            currentBio: p.bio,
            onSave: (name, bio) => context.read<ProfileBloc>().add(
              ProfileUpdated(displayName: name, bio: bio),
            ),
          );
        }

        return CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            ProfileSliverAppBar(
              displayName: displayName,
              bannerUrl: p.bannerUrl,
              bannerColor: p.bannerColor,
              photoUrl: photoUrl,
              collapsed: _collapsed,
              collapseProgress: _collapseProgress,
              onChangeBanner: _changeBanner,
              onAvatarTap: _changeAvatar,
              actions: [
                NotificationBellButton(compact: true),
                const SizedBox(width: 8),
                ProfileAppBarBadge(
                  icon: Icons.edit_outlined,
                  tooltip: 'Редактировать',
                  onTap: openEditProfile,
                ),
                const SizedBox(width: 8),
                ProfileAppBarBadge(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Поделиться',
                  onTap: () => shareProfile(
                    context,
                    displayName: displayName,
                    handle: handle,
                  ),
                ),
                const SizedBox(width: 8),
                ProfileAppBarBadge(
                  icon: Icons.settings_outlined,
                  tooltip: 'Настройки',
                  onTap: () => SettingsScreen.open(context),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: ProfileIdentityHeader(
                displayName: displayName,
                handle: handle,
                bio: p.bio,
                onEditBio: openEditProfile,
              ),
            ),
            SliverToBoxAdapter(
              child: _bannerAd != null
                  ? SizedBox(
                      height: _bannerAd?.size.height.toDouble() ?? 0,
                      width: _bannerAd?.size.width.toDouble() ?? 0,
                      child: AdWidget(ad: _bannerAd!),
                    )
                  : null,
            ),
            SliverToBoxAdapter(
              child: ProfileStatsRow(
                uploads: '${p.uploads}',
                followers: p.followers,
                following: p.following,
                onFollowersTap: () => FollowListScreen.open(
                  context,
                  targetUid: currentUid,
                  title: displayName,
                  initialType: FollowListType.followers,
                ),
                onFollowingTap: () => FollowListScreen.open(
                  context,
                  targetUid: currentUid,
                  title: displayName,
                  initialType: FollowListType.following,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ProfileMusicStatus(
                music: p.statusMusic,
                editable: true,
                onChanged: (m) => context.read<ProfileBloc>().add(
                  ProfileStatusMusicUpdated(m),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ProfileAnalyticsCard(
                authorUid: p.uid,
                momentsLabel: '${p.uploads}',
                totalViewsInitial: p.totalViews,
                engagementLabel: p.engagementRate,
              ),
            ),
            SliverToBoxAdapter(
              child: ProfileMomentsHeader(count: p.moments.length),
            ),
            if (p.moments.isEmpty)
              const SliverToBoxAdapter(child: ProfileEmptyMoments())
            else
              ProfileMomentsGrid(
                moments: p.moments,
                onOpen: (index) =>
                    openMoment(p.moments.map((e) => e.post).toList(), index),
                onLongPress: showMomentActions,
              ),
            SliverToBoxAdapter(
              child: _LinkedAccountsSection(providers: providers),
            ),
            if (p.activities.isNotEmpty || p.events.isNotEmpty)
              SliverToBoxAdapter(
                child: _ActivitySection(
                  activities: p.activities,
                  events: p.events,
                ),
              ),
            // Вход в настройки — маленькая кнопка в шапке профиля, правее
            // «Поделиться».
            SliverToBoxAdapter(child: SizedBox(height: 28 + dockInset)),
          ],
        );
      },
    );
  }
}

class _LinkedAccountsSection extends StatelessWidget {
  const _LinkedAccountsSection({required this.providers});

  final List<dynamic> providers;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 8),
          child: Text('Linked Accounts', style: Z.display(22)),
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
      ],
    );
  }
}

class _ActivitySection extends StatelessWidget {
  const _ActivitySection({required this.activities, required this.events});

  final List<String> activities;
  final List<ProfileEventItem> events;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 8),
          child: Text('Recent Activity History', style: Z.display(22)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: [
              for (int i = 0; i < activities.length; i++) ...[
                if (i > 0) const ZDash(),
                ProfileActivityRow(activities[i]),
              ],
              if (activities.isNotEmpty && events.isNotEmpty) const ZDash(),
              for (int i = 0; i < events.length; i++) ...[
                if (i > 0) const ZDash(),
                ProfileEventRow(events[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Нижний лист с действиями над собственным моментом: редактировать / удалить.
class _MomentActionsSheet extends StatelessWidget {
  const _MomentActionsSheet({required this.isPrivate});

  final bool isPrivate;

  @override
  Widget build(BuildContext context) {
    if (Z.isVk) {
      return Container(
        decoration: BoxDecoration(
          color: Z.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: Z.cardBorder, width: 0.8)),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          MediaQuery.paddingOf(context).bottom + 14,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Z.ink3.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            _SheetAction(
              icon: Icons.edit_outlined,
              label: 'Редактировать момент',
              subtitle: 'Фото, описание, музыка, хештеги и приватность',
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            const SizedBox(height: 6),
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
      );
    }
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
                  color: Z.outline.withValues(alpha: 0.16),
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
