import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../../../explore/presentation/screens/explore_screen.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../share_moment/presentation/screens/share_moment_screen.dart';

/// Hosts the four dock tabs. Notifications, Moment View and Share Moment
/// are pushed on top of it. Публикация момента открывается центральной
/// кнопкой «+» прямо в доке.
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
    // Системный отступ снизу (жестовая навигация / home indicator).
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Z.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Резервируем место под плавающий док, чтобы контент вкладок
          // (Profile / Settings в том числе) заканчивался над навигацией,
          // а не уходил под неё. Внешний отступ дока — 10, плюс системный.
          Padding(
            padding: EdgeInsets.only(
              bottom: bottomInset + 10 + ZDock.occupiedHeight,
            ),
            child: IndexedStack(
              index: _index,
              children: [
                FeedScreen(refreshSignal: _feedRefresh),
                ExploreScreen(refreshSignal: _exploreRefresh),
                const ProfileScreen(),
                const SettingsScreen(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ZDock(
                      index: _index,
                      onChanged: _onTabChanged,
                      onCompose: _openComposer,
                      onReselect: (i) {
                        if (i == 0) _feedRefresh.value++;
                        if (i == 1) _exploreRefresh.value++;
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
