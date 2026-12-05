import 'package:share_moment/src/core/consts/theme/zest.dart';

import 'package:flutter/material.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: IndexedStack(
        index: _index,
        children: const [
          FeedScreen(),
          ExploreScreen(),
          ProfileScreen(),
          SettingsScreen(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: _index < 2
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 10,
              mainAxisSize: MainAxisSize.min,
              children: [
                ZFab(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ShareMomentScreen(),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                    child: ZDock(
                      index: _index,
                      onChanged: (i) => setState(() => _index = i),
                    ),
                  ),
                ),
              ],
            )
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                child: ZDock(
                  index: _index,
                  onChanged: (i) => setState(() => _index = i),
                ),
              ),
            ),
    );
  }
}
