import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/notification/presentation/screens/notifications_screen.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:share_moment/src/features/settings/presentation/screens/active_devices_screen.dart';
import 'package:share_moment/src/features/settings/presentation/widget/settings_widgets.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context, String handle) async {
    final confirmed = await showSignOutSheet(context, handle: handle);
    if (confirmed == true && context.mounted) {
      context.read<AuthBloc>().add(const AuthSignOutRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select<AuthBloc, User?>(
      (bloc) => bloc.state is AuthAuthenticated
          ? (bloc.state as AuthAuthenticated).user
          : FirebaseAuth.instance.currentUser,
    );
    final profileName = context.select<ProfileBloc, String?>(
      (bloc) => bloc.state.data.displayName,
    );
    final displayName = (profileName != null && profileName.isNotEmpty)
        ? profileName
        : user.displayNameOrFallback;
    final uid = user?.uid ?? '';
    final deviceService = context.read<DeviceSessionService>();

    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, state) {
        final s = state.data;
        final bloc = context.read<SettingsBloc>();

        return ZPage(
          children: [
            ZHeader(
              title: 'Settings',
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
                fill: Z.primary,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.display(30, color: Z.onPrimary),
                    ),
                    if (user?.email != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        user!.email!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Z.text(
                          12.5,
                          w: FontWeight.w600,
                          color: Z.onPrimary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    ZBadge(
                      user.handle,
                      fill: Z.primarySoft,
                      color: Z.onPrimarySoft,
                      size: 12,
                    ),
                  ],
                ),
              ),
            ),
            SettingsGroup(
              rows: [
                SettingsRow(
                  icon: Icons.notifications_none,
                  tone: ZTone.primary,
                  title: 'Push Notifications',
                  sub: 'Get alerts when friends comment on your moments',
                  trailing: ZSwitch(
                    value: s.pushNotifications,
                    onChanged: (v) => bloc.add(SettingsPushToggled(v)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.bookmark_border,
                  tone: ZTone.secondary,
                  title: 'Auto-Save to Camera Roll',
                  sub: 'Save unedited captures to your device automatically',
                  trailing: ZSwitch(
                    value: s.autoSaveToCameraRoll,
                    onChanged: (v) => bloc.add(SettingsAutoSaveToggled(v)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.play_arrow_rounded,
                  tone: ZTone.tertiary,
                  title: 'Video Quality',
                  sub: 'Default resolution for uploaded clips',
                  trailing: SettingsValue(s.videoQuality.label),
                  onTap: () => showVideoQualitySheet(
                    context,
                    current: s.videoQuality,
                    onSelected: (q) => bloc.add(SettingsVideoQualityChanged(q)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsGroup(
              rows: [
                SettingsRow(
                  icon: Icons.person_outline,
                  tone: ZTone.secondary,
                  title: 'Connected Accounts',
                  sub: 'Active sign-in methods for your profile',
                  trailing: SettingsValue(user.connectedSummary),
                  onTap: () => showConnectedAccountsSheet(
                    context,
                    providers: user.linkedProviders,
                  ),
                ),
                SettingsRow(
                  icon: Icons.devices_outlined,
                  tone: ZTone.primary,
                  title: 'Active Devices',
                  sub: 'Manage phones logged in to your account',
                  trailing: StreamBuilder<List<DeviceSession>>(
                    stream: deviceService.watchSessions(uid),
                    builder: (context, snap) {
                      final count = snap.data?.length ?? 0;
                      final label = count == 1 ? '1 device' : '$count devices';
                      return SettingsValue(label);
                    },
                  ),
                  onTap: () => ActiveDevicesScreen.open(context),
                ),
                SettingsRow(
                  icon: Icons.lock_outline,
                  tone: ZTone.tertiary,
                  title: 'Private Account',
                  sub: 'Only approved followers can view your feed',
                  trailing: ZSwitch(
                    value: s.privateAccount,
                    onChanged: (v) =>
                        bloc.add(SettingsPrivateAccountToggled(v)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.block,
                  tone: ZTone.primary,
                  title: 'Blocked Users',
                  sub: 'Manage blocked profiles and hidden tags',
                  trailing: SettingsValue('${s.blockedUsers.length} accounts'),
                  onTap: () => showBlockedUsersSheet(
                    context,
                    users: s.blockedUsers,
                    onUnblock: (id) => bloc.add(SettingsUserUnblocked(id)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsGroup(
              rows: [
                SettingsRow(
                  icon: Icons.logout_rounded,
                  tone: ZTone.primary,
                  title: 'Sign Out',
                  sub: 'Log out from ${user.handle} on this device',
                  titleColor: Z.danger,
                  trailing: const ZChevron(),
                  onTap: () => _confirmSignOut(context, user.handle),
                ),
              ],
            ),
            const SizedBox(height: 60),
          ],
        );
      },
    );
  }
}
