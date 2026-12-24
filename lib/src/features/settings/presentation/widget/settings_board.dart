import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/localization/language_picker.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:share_moment/src/features/settings/presentation/screens/active_devices_screen.dart';
import 'package:share_moment/src/features/settings/presentation/widget/settings_widgets.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SettingsBoard extends StatelessWidget {
  const SettingsBoard({super.key});

  static EdgeInsets get _groupPadding =>
      EdgeInsets.symmetric(horizontal: Z.isVk ? 16 : 22);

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
    final uid = user?.uid ?? '';
    final deviceService = context.read<DeviceSessionService>();

    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, state) {
        final s = state.data;
        final bloc = context.read<SettingsBloc>();
        final l10n = context.l10n;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsGroup(
              padding: _groupPadding,
              rows: [
                SettingsRow(
                  icon: Icons.notifications_none,
                  tone: ZTone.primary,
                  title: l10n.pushNotificationsTitle,
                  sub: l10n.pushNotificationsSub,
                  trailing: ZSwitch(
                    value: s.pushNotifications,
                    onChanged: (v) => bloc.add(SettingsPushToggled(v)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.blur_on_rounded,
                  tone: ZTone.primary,
                  title: l10n.liquidGlassTitle,
                  sub: l10n.liquidGlassSub,
                  trailing: ZSwitch(
                    value: s.glassDock,
                    onChanged: (v) => bloc.add(SettingsGlassDockToggled(v)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.view_agenda_outlined,
                  tone: ZTone.secondary,
                  title: l10n.bottomNavTitle,
                  sub: l10n.bottomNavSub,
                  trailing: SettingsValue(
                    s.navLabelMode == NavLabelMode.iconOnly
                        ? l10n.navIconsOnly
                        : l10n.navLabels,
                  ),
                  onTap: () => showNavLabelModeSheet(
                    context,
                    current: s.navLabelMode,
                    onSelected: (m) =>
                        bloc.add(SettingsNavLabelModeChanged(m)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.dark_mode_outlined,
                  tone: ZTone.tertiary,
                  title: l10n.appearanceTitle,
                  sub: l10n.appearanceSub,
                  trailing: SettingsValue(switch (s.themeMode) {
                    AppThemeMode.system => l10n.themeSystem,
                    AppThemeMode.light => l10n.themeLight,
                    AppThemeMode.dark => l10n.themeDark,
                  }),
                  onTap: () => showThemeModeSheet(
                    context,
                    current: s.themeMode,
                    onSelected: (m) => bloc.add(SettingsThemeModeChanged(m)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.auto_awesome_rounded,
                  tone: ZTone.secondary,
                  title: l10n.appLogoTitle,
                  sub: l10n.appLogoSub,
                  trailing: SettingsValue(s.logoStyle.label),
                  onTap: () => showLogoStyleSheet(
                    context,
                    current: s.logoStyle,
                    onSelected: (l) => bloc.add(SettingsLogoStyleChanged(l)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.palette_outlined,
                  tone: ZTone.primary,
                  title: l10n.appDesignTitle,
                  sub: l10n.appDesignSub,
                  trailing: SettingsValue(s.appDesign.label),
                  onTap: () => showAppDesignSheet(
                    context,
                    current: s.appDesign,
                    onSelected: (skin) =>
                        bloc.add(SettingsAppDesignChanged(skin)),
                  ),
                ),
                SettingsRow(
                  icon: Icons.language_rounded,
                  tone: ZTone.secondary,
                  title: l10n.languageTitle,
                  sub: l10n.languageSubtitle,
                  trailing: SettingsValue(s.language.label),
                  onTap: () => showLanguageSheet(
                    context,
                    current: s.language,
                    onSelected: (lang) =>
                        bloc.add(SettingsLanguageChanged(lang)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsGroup(
              padding: _groupPadding,
              rows: [
                SettingsRow(
                  icon: Icons.person_outline,
                  tone: ZTone.secondary,
                  title: l10n.connectedAccountsTitle,
                  sub: l10n.connectedAccountsSub,
                  trailing: SettingsValue(user.connectedSummary),
                  onTap: () => showConnectedAccountsSheet(
                    context,
                    providers: user.linkedProviders,
                  ),
                ),
                SettingsRow(
                  icon: Icons.devices_outlined,
                  tone: ZTone.primary,
                  title: l10n.activeDevicesTitle,
                  sub: l10n.activeDevicesSub,
                  trailing: StreamBuilder<List<DeviceSession>>(
                    stream: deviceService.watchSessions(uid),
                    builder: (context, snap) {
                      final count = snap.data?.length ?? 0;
                      return SettingsValue(l10n.deviceCount(count));
                    },
                  ),
                  onTap: () => ActiveDevicesScreen.open(context),
                ),
                SettingsRow(
                  icon: Icons.lock_outline,
                  tone: ZTone.tertiary,
                  title: l10n.privateAccountTitle,
                  sub: l10n.privateAccountSub,
                  trailing: ZSwitch(
                    value: s.privateAccount,
                    // Тап по переключателю не меняет состояние — открываем
                    // диалог «Скоро».
                    onChanged: (_) => showComingSoonDialog(
                      context,
                      featureName: l10n.privateAccountTitle,
                    ),
                  ),
                  onTap: () => showComingSoonDialog(
                    context,
                    featureName: l10n.privateAccountTitle,
                  ),
                ),
                SettingsRow(
                  icon: Icons.block,
                  tone: ZTone.primary,
                  title: l10n.blockedUsersTitle,
                  sub: l10n.blockedUsersSub,
                  trailing: SettingsValue(
                    l10n.accountsCount(s.blockedUsers.length),
                  ),
                  onTap: () => showComingSoonDialog(
                    context,
                    featureName: l10n.blockedUsersTitle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsGroup(
              padding: _groupPadding,
              rows: [
                SettingsRow(
                  icon: Icons.logout_rounded,
                  tone: ZTone.primary,
                  title: l10n.signOut,
                  sub: l10n.signOutSub(user.handle),
                  titleColor: Z.danger,
                  trailing: const ZChevron(),
                  onTap: () => _confirmSignOut(context, user.handle),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
