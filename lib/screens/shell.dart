import 'package:flutter/material.dart';

import '../theme/zest.dart';
import '../widgets/zest_widgets.dart';
import 'explore_screen.dart';
import 'feed_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'share_moment_screen.dart';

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
      floatingActionButton: _index < 2
          ? ZFab(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ShareMomentScreen()),
              ),
            )
          : null,
      bottomNavigationBar: SafeArea(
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
