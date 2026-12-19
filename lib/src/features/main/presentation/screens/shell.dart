import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/profile_widget_sync.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/widgets/z_app_icon.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';

import '../../../../../widgets/glass_dock.dart';
import '../../../../../widgets/z_nav_rail.dart';
import '../../../../../widgets/zest_widgets.dart';
import '../../../chat/presentation/screens/chat_screen.dart';
import '../../../explore/presentation/screens/explore_screen.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../share_moment/presentation/screens/share_moment_screen.dart';

/// Hosts the four dock tabs. Notifications, Moment View and Share Moment
/// are pushed on top of it. Публикация момента открывается центральной
/// кнопкой «+» прямо в доке.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  int _index = 0;

  /// Порядок вкладок в ряду навбара слева-направо: Feed, Explore, Chat, Profile.
  static const List<int> _navOrder = [0, 1, 3, 2];

  static int _slotOf(int index) => _navOrder.indexOf(index);

  static double _tabEase(double t) => Curves.easeInOutCubic.transform(t);

  static const Duration _tabTransitionDuration = Duration(milliseconds: 380);

  late final AnimationController _tabTransition;

  double _fromSlot = 0;
  double _toSlot = 0;

  double get _currentSlot =>
      _fromSlot + (_toSlot - _fromSlot) * _tabEase(_tabTransition.value);

  final ValueNotifier<int> _feedRefresh = ValueNotifier<int>(0);
  final ValueNotifier<int> _exploreRefresh = ValueNotifier<int>(0);
  final ValueNotifier<int> _profileRefresh = ValueNotifier<int>(0);
  final ValueNotifier<int> _chatRefresh = ValueNotifier<int>(0);

  ProfileWidgetSync? _widgetSync;

  bool _navVisible = true;
  double? _lastScrollPixels;

  final GlobalKey _dockProbeKey = GlobalKey();
  bool _dockOnDark = false;
  bool _probing = false;
  DateTime _lastProbeAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _probeInterval = Duration(milliseconds: 280);

  late AppSkin _lastSkin;
  AppThemeMode? _lastThemeMode;

  @override
  void initState() {
    super.initState();
    _lastSkin = Z.skin;
    _tabTransition = AnimationController(
      vsync: this,
      duration: _tabTransitionDuration,
      value: 1,
    );
    _fromSlot = _toSlot = _slotOf(_index).toDouble();
    _tabTransition.addStatusListener(_onTabTransitionStatus);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _widgetSync = ProfileWidgetSync(
        profileBloc: context.read<ProfileBloc>(),
        momentRepository: context.read<MomentRepository>(),
      )..start(user);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeProbeDock(force: true);
    });
  }

  @override
  void dispose() {
    _widgetSync?.stop();
    _tabTransition.removeStatusListener(_onTabTransitionStatus);
    _tabTransition.dispose();
    _feedRefresh.dispose();
    _exploreRefresh.dispose();
    _profileRefresh.dispose();
    _chatRefresh.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    if (index == _index) {
      _refreshTab(index);
      return;
    }
    final double from = _currentSlot;
    setState(() {
      _index = index;
      _fromSlot = from;
      _toSlot = _slotOf(index).toDouble();
    });
    _tabTransition.forward(from: 0);
    _lastScrollPixels = null;
    _setNavVisible(true);
  }

  void _onTabTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _maybeProbeDock(force: true);
  }

  void _refreshTab(int index) {
    switch (index) {
      case 0:
        _feedRefresh.value++;
      case 1:
        _exploreRefresh.value++;
      case 2:
        _profileRefresh.value++;
      case 3:
        _chatRefresh.value++;
    }
  }

  void _setNavVisible(bool value) {
    if (_navVisible == value) return;
    setState(() => _navVisible = value);
  }

  void _maybeProbeDock({bool force = false}) {
    if (Z.skin != AppSkin.vk) return;
    if (_tabTransition.isAnimating) return;
    final DateTime now = DateTime.now();
    if (!force && now.difference(_lastProbeAt) < _probeInterval) return;
    _lastProbeAt = now;
    unawaited(_probeDockBackdrop());
  }

  Future<void> _probeDockBackdrop() async {
    if (_probing) return;
    final BuildContext? probeContext = _dockProbeKey.currentContext;
    if (probeContext == null) return;
    final RenderObject? boundary = probeContext.findRenderObject();
    if (boundary is! RenderRepaintBoundary || boundary.debugNeedsPaint) return;

    _probing = true;
    try {
      final ui.Image image = await boundary.toImage(pixelRatio: 0.06);
      final int width = image.width;
      final int height = image.height;
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      image.dispose();
      if (bytes == null || width <= 0 || height <= 0) return;

      final int startRow = (height * 0.75).floor().clamp(0, height - 1);
      double sumR = 0;
      double sumG = 0;
      double sumB = 0;
      int count = 0;
      for (int y = startRow; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final int i = (y * width + x) * 4;
          sumR += bytes.getUint8(i);
          sumG += bytes.getUint8(i + 1);
          sumB += bytes.getUint8(i + 2);
          count++;
        }
      }
      if (count == 0) return;
      final double r = sumR / count / 255.0;
      final double g = sumG / count / 255.0;
      final double b = sumB / count / 255.0;

      final double a = Z.glass.a;
      final double effectiveR = r * (1 - a) + Z.glass.r * a;
      final double effectiveG = g * (1 - a) + Z.glass.g * a;
      final double effectiveB = b * (1 - a) + Z.glass.b * a;
      final double luminance =
          0.2126 * effectiveR + 0.7152 * effectiveG + 0.0722 * effectiveB;

      final bool onDark = luminance < 0.5;
      if (mounted && onDark != _dockOnDark) {
        setState(() => _dockOnDark = onDark);
      }
    } catch (_) {
      // Кадр ещё рисуется — следующая проба уточнит значение.
    } finally {
      _probing = false;
    }
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollStartNotification) {
      _lastScrollPixels = notification.metrics.pixels;
      return false;
    }
    if (notification is ScrollEndNotification) {
      _lastScrollPixels = null;
      _setNavVisible(true);
      _maybeProbeDock(force: true);
      return false;
    }
    if (notification is! ScrollUpdateNotification) return false;

    final metrics = notification.metrics;
    final pixels = metrics.pixels;
    final last = _lastScrollPixels ?? pixels;
    _lastScrollPixels = pixels;

    final atBottom =
        metrics.maxScrollExtent > 0 && pixels >= metrics.maxScrollExtent - 12;
    if (atBottom) {
      _setNavVisible(true);
      return false;
    }

    final delta = pixels - last;
    if (delta > 2) {
      _setNavVisible(false);
    } else if (delta < -2) {
      _setNavVisible(true);
    }
    _maybeProbeDock();
    return false;
  }

  void _openComposer() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ShareMomentScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final glassDock = context.select<SettingsBloc, bool>(
      (bloc) => bloc.state.data.glassDock,
    );
    final showLabels =
        context.select<SettingsBloc, NavLabelMode>(
          (bloc) => bloc.state.data.navLabelMode,
        ) ==
        NavLabelMode.labelAndIcon;
    final currentThemeMode = context.select<SettingsBloc, AppThemeMode>(
      (bloc) => bloc.state.data.themeMode,
    );
    final currentSkin = context.select<SettingsBloc, AppSkin>(
      (bloc) => bloc.state.data.appDesign,
    );

    if (currentSkin != _lastSkin || currentThemeMode != _lastThemeMode) {
      final skinChanged = currentSkin != _lastSkin;
      _lastSkin = currentSkin;
      _lastThemeMode = currentThemeMode;
      if (skinChanged) {
        _tabTransition.duration = _tabTransitionDuration;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _fromSlot = _toSlot = _slotOf(_index).toDouble();
          _tabTransition.forward(from: 0);
          _maybeProbeDock(force: true);
        });
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _maybeProbeDock(force: true);
        });
      }
    }

    final bool vk = Z.skin == AppSkin.vk;
    final bool wide = ZLayout.isWide(context);
    final double railWidth = _NavRail.widthFor(context, showLabels);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final barHeight = vk
        ? (showLabels ? ZDock.vkBarHeight : ZDock.vkIconOnlyBarHeight)
        : (showLabels ? ZDock.occupiedHeight : ZDock.iconOnlyOccupiedHeight);
    // На широких экранах нижнего дока нет — контент не резервирует под него
    // место. На телефонах отступ считается как раньше.
    final dockInset = wide ? 0.0 : safeBottom + barHeight;

    final content = ZDockInset(
      // На широких экранах нижнего дока нет — рейл стоит слева, поэтому
      // нижний отступ обнуляем, чтобы под контентом не оставалось пустоты.
      bottom: wide ? 0 : dockInset,
      child: _SlidingTabs(
        index: _index,
        fromSlot: _fromSlot,
        toSlot: _toSlot,
        progress: _tabTransition,
        children: [
          FeedScreen(refreshSignal: _feedRefresh),
          ExploreScreen(refreshSignal: _exploreRefresh),
          ProfileScreen(refreshSignal: _profileRefresh),
          ChatScreen(refreshSignal: _chatRefresh),
        ],
      ),
    );

    final Widget measuredContent = (vk && !glassDock && !wide)
        ? RepaintBoundary(key: _dockProbeKey, child: content)
        : content;

    final Widget scrollableContent = NotificationListener<ScrollNotification>(
      onNotification: _handleScroll,
      child: measuredContent,
    );

    // Широкие экраны (развёрнутый складной, планшет, Duo): нижний док заменяем
    // на боковой рейл [ZNavRail] — колонка сбоку не растягивается на всю ширину
    // и оставляет контенту читаемую ширину. Стеклянный док — тоже нижний, на
    // широких экранах он уступает место рейлу.
    if (wide) {
      return Scaffold(
        backgroundColor: Z.canvas,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZNavRail(
              index: _index,
              onChanged: _onTabChanged,
              onCompose: _openComposer,
              onReselect: _refreshTab,
              showLabels: showLabels,
            ),
            Expanded(child: scrollableContent),
          ],
        ),
      );
    }

    if (glassDock) {
      return ZGlassDock(
        body: scrollableContent,
        index: _index,
        onChanged: _onTabChanged,
        onCompose: _openComposer,
        onReselect: _refreshTab,
        visible: _navVisible,
        showLabels: showLabels,
      );
    }

    if (wide) {
      return Scaffold(
        backgroundColor: Z.canvas,
        body: ZLeadingInsetScope(
          inset: railWidth,
          child: Row(
            children: [
              _NavRail(
                index: _index,
                showLabels: showLabels,
                onChanged: _onTabChanged,
                onCompose: _openComposer,
                onReselect: _refreshTab,
              ),
              Expanded(child: scrollableContent),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Z.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          scrollableContent,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ZDock(
              index: _index,
              onChanged: _onTabChanged,
              onCompose: _openComposer,
              onReselect: _refreshTab,
              onDarkBackground: _dockOnDark,
              showLabels: showLabels,
            ),
          ),
        ],
      ),
    );
  }
}

class _SlidingTabs extends StatelessWidget {
  const _SlidingTabs({
    required this.index,
    required this.fromSlot,
    required this.toSlot,
    required this.progress,
    required this.children,
  });

  final int index;
  final double fromSlot;
  final double toSlot;
  final Animation<double> progress;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final double t = _ShellState._tabEase(progress.value);
        final double slot = fromSlot + (toSlot - fromSlot) * t;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (int i = 0; i < children.length; i++)
                _buildTab(i, _ShellState._slotOf(i) - slot, children[i]),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTab(int i, double d, Widget child) {
    final bool centered = d.abs() < 0.002;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: i != index,
        child: ExcludeSemantics(
          excluding: !centered,
          child: FractionalTranslation(
            translation: Offset(d, 0),
            child: RepaintBoundary(child: Z.backdrop(child: child)),
          ),
        ),
      ),
    );
  }
}

/// Левый рейл навигации для планшетов и развёрнутых складных устройств.
///
/// Заменяет нижний док: сверху логотип, затем четыре вкладки и кнопка «+».
/// Оформление зависит от активного скина: Lumen — «стекло» ([Z.glass] с
/// [Z.glassBorder]), Zest — плотная панель ([Z.surface] с [Z.outline]).
class _NavRail extends StatelessWidget {
  const _NavRail({
    required this.index,
    required this.showLabels,
    required this.onChanged,
    required this.onCompose,
    required this.onReselect,
  });

  final int index;
  final bool showLabels;
  final ValueChanged<int> onChanged;
  final VoidCallback onCompose;
  final ValueChanged<int> onReselect;

  /// Порядок вкладок по вертикали: Feed, Explore, Chat, Profile.
  static const List<int> _order = [0, 1, 3, 2];
  static const List<(ZIconGlyph, String)> _meta = [
    (ZIconGlyph.feed, 'Feed'),
    (ZIconGlyph.explore, 'Explore'),
    (ZIconGlyph.chat, 'Chat'),
    (ZIconGlyph.person, 'Profile'),
  ];

  /// Компактный рейл только с иконками (80) на средних экранах; расширенный
  /// рейл с подписями (210) на больших планшетах, когда включены подписи.
  static double widthFor(BuildContext context, bool showLabels) {
    final double w = ZLayout.widthOf(context);
    final bool expanded = showLabels && w >= 1050;
    return expanded ? 210 : 80;
  }

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.isVk;
    final double width = widthFor(context, showLabels);
    final bool expanded = width > 120;

    final Widget body = SafeArea(
      right: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 16),
          ZLogo(size: expanded ? 44 : 36, rotation: vk ? 0 : -0.06),
          const SizedBox(height: 22),
          for (int i = 0; i < _order.length; i++) ...[
            _RailItem(
              glyph: _meta[i].$1,
              label: _meta[i].$2,
              selected: _order[i] == index,
              showLabel: expanded,
              onTap: () {
                Z.hapticTap();
                final int slot = _order[i];
                if (slot == index) {
                  onReselect(slot);
                } else {
                  onChanged(slot);
                }
              },
            ),
            const SizedBox(height: 6),
          ],
          const Spacer(),
          _RailItem(
            glyph: ZIconGlyph.add,
            label: 'Create',
            selected: false,
            showLabel: expanded,
            accent: true,
            onTap: () {
              Z.hapticTap();
              onCompose();
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: vk ? Z.glass : Z.surface,
        border: Border(
          right: BorderSide(
            color: vk ? Z.glassBorder : Z.outline,
            width: vk ? 0.8 : 2,
          ),
        ),
      ),
      child: vk
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(
                sigmaX: Z.glassBlur,
                sigmaY: Z.glassBlur,
              ),
              child: body,
            )
          : body,
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.showLabel,
    required this.onTap,
    this.accent = false,
  });

  final ZIconGlyph glyph;
  final String label;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.isVk;
    final Color fg = accent
        ? Z.onPrimary
        : (selected ? Z.primary : (vk ? Z.ink : Z.ink2));
    final Color? bg = accent
        ? Z.primary
        : (selected ? Z.primarySoft.withValues(alpha: 0.55) : null);

    final Border? border = accent
        ? Border.all(color: Z.primary, width: 1.4)
        : (selected
              ? Border.all(
                  color: vk ? Z.glassBorder : Z.primary,
                  width: 1.6,
                )
              : (vk ? null : Border.all(color: Z.line2, width: 1.4)));

    final Widget inner = showLabel
        ? Row(
            children: [
              ZAppIcon(glyph, size: 24, color: fg, filled: selected),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(14, w: FontWeight.w700, color: fg),
                ),
              ),
            ],
          )
        : Center(child: ZAppIcon(glyph, size: 25, color: fg, filled: selected));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Z.motionFast,
        curve: Z.motionCurve,
        height: 54,
        width: showLabel ? null : 60,
        padding: EdgeInsets.symmetric(horizontal: showLabel ? 14 : 0),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(showLabel ? 16 : 18),
          border: border,
        ),
        child: inner,
      ),
    );
  }
}
