import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../explore/presentation/screens/explore_screen.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../share_moment/presentation/screens/share_moment_screen.dart';

/// Hosts the four dock tabs. Notifications, Moment View and Share Moment
/// are pushed on top of it.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  /// Сигнал для ленты: увеличивается при повторном тапе по вкладке «Feed»,
  /// чтобы лента обновилась, как в TikTok.
  final ValueNotifier<int> _feedRefresh = ValueNotifier<int>(0);

  /// Сигнал для «Explore»: увеличивается при каждом открытии вкладки, чтобы
  /// список моментов каждый раз перемешивался по-новому.
  final ValueNotifier<int> _exploreRefresh = ValueNotifier<int>(0);

  @override
  void dispose() {
    _feedRefresh.dispose();
    _exploreRefresh.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    setState(() => _index = index);
    if (index == 1) _exploreRefresh.value++;
  }

  void _openComposer() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ShareMomentScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          IndexedStack(
            index: _index,
            children: [
              FeedScreen(refreshSignal: _feedRefresh),
              ExploreScreen(refreshSignal: _exploreRefresh),
              const ProfileScreen(),
              const SettingsScreen(),
            ],
          ),
          Positioned.fill(
            bottom: 5,
            left: 0,
            right: 0,
            child: _DraggableFabOverlay(
              visible: _index < 2,
              onTap: _openComposer,
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ZDock(
            index: _index,
            onChanged: _onTabChanged,
            onReselect: (i) {
              if (i == 0) _feedRefresh.value++;
              if (i == 1) _exploreRefresh.value++;
            },
          ),
        ),
      ),
    );
  }
}

class _DraggableFabOverlay extends StatefulWidget {
  const _DraggableFabOverlay({required this.visible, required this.onTap});

  final bool visible;
  final VoidCallback onTap;

  @override
  State<_DraggableFabOverlay> createState() => _DraggableFabOverlayState();
}

class _DraggableFabOverlayState extends State<_DraggableFabOverlay>
    with SingleTickerProviderStateMixin {
  static const double _fabSize = 54;
  static const double _edgeInset = 14;
  static const double _dockClearance = 110;

  late final AnimationController _settleController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..addStatusListener(_onSettleStatus);

  Animation<Offset>? _settleAnimation;
  Offset? _position;
  Offset? _dragStartPosition;
  Offset? _pointerStart;
  Offset? _settleTarget;
  bool _settling = false;

  @override
  void dispose() {
    _settleController.dispose();
    super.dispose();
  }

  void _onSettleStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() {
      _position = _settleTarget;
      _settling = false;
    });
  }

  Offset _clampPosition(Offset value, Size size, double topInset) {
    final minX = _edgeInset;
    final maxX = math.max(minX, size.width - _fabSize - _edgeInset);
    final minY = topInset + _edgeInset;
    final maxY = math.max(minY, size.height - _fabSize - _dockClearance);
    return Offset(
      value.dx.clamp(minX, maxX).toDouble(),
      value.dy.clamp(minY, maxY).toDouble(),
    );
  }

  Offset _currentPosition(Size size, double topInset) {
    final defaultPosition = Offset(
      size.width - _fabSize - _edgeInset,
      size.height - _fabSize - _dockClearance,
    );
    final value = _settling && _settleAnimation != null
        ? _settleAnimation!.value
        : _position ?? defaultPosition;
    return _clampPosition(value, size, topInset);
  }

  void _startDrag(DragStartDetails details, Size size, double topInset) {
    _settleController.stop();
    _dragStartPosition = _currentPosition(size, topInset);
    _pointerStart = details.globalPosition;
    setState(() => _settling = false);
  }

  void _updateDrag(DragUpdateDetails details, Size size, double topInset) {
    final origin = _dragStartPosition;
    final pointer = _pointerStart;
    if (origin == null || pointer == null) return;
    setState(() {
      _position = _clampPosition(
        origin + details.globalPosition - pointer,
        size,
        topInset,
      );
    });
  }

  void _finishDrag(DragEndDetails details, Size size, double topInset) {
    final current = _position ?? _dragStartPosition;
    if (current == null) return;
    final projected = _clampPosition(
      current + details.velocity.pixelsPerSecond * 0.075,
      size,
      topInset,
    );
    final distance = (projected - current).distance;
    _dragStartPosition = null;
    _pointerStart = null;

    if (distance < 2) {
      setState(() => _position = current);
      return;
    }

    _settleTarget = projected;
    _settleController.duration = Duration(
      milliseconds: (180 + distance * 1.5).clamp(180, 420).round(),
    );
    _settleAnimation = Tween<Offset>(
      begin: current,
      end: projected,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_settleController);
    setState(() => _settling = true);
    _settleController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;

        return Stack(
          fit: StackFit.expand,
          children: [
            if (widget.visible)
              AnimatedBuilder(
                animation: _settleController,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (details) => _startDrag(details, size, topInset),
                  onPanUpdate: (details) =>
                      _updateDrag(details, size, topInset),
                  onPanEnd: (details) => _finishDrag(details, size, topInset),
                  onPanCancel: () => _finishDrag(
                    DragEndDetails(velocity: Velocity.zero),
                    size,
                    topInset,
                  ),
                  child: ZFab(onTap: widget.onTap),
                ),
                builder: (context, child) {
                  final currentPosition = _currentPosition(size, topInset);
                  return Positioned(
                    left: currentPosition.dx,
                    top: currentPosition.dy,
                    child: child!,
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
