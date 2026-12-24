import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/widgets/zest_shimmer.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class ActiveDevicesScreen extends StatefulWidget {
  const ActiveDevicesScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ActiveDevicesScreen()));
  }

  @override
  State<ActiveDevicesScreen> createState() => _ActiveDevicesScreenState();
}

class _ActiveDevicesScreenState extends State<ActiveDevicesScreen> {
  String? _currentDeviceId;
  final Set<String> _removingIds = {};

  @override
  void initState() {
    super.initState();
    _loadCurrentDevice();
  }

  Future<void> _loadCurrentDevice() async {
    try {
      final meta = await context.read<DeviceSessionService>().currentMetadata();
      if (!mounted) return;
      setState(() => _currentDeviceId = meta.deviceId);
    } catch (_) {}
  }

  IconData _platformIcon(String platform) {
    switch (platform.toLowerCase()) {
      case 'ios':
        return Icons.phone_iphone_rounded;
      case 'android':
        return Icons.phone_android_rounded;
      case 'web':
        return Icons.language_rounded;
      default:
        return Icons.devices_rounded;
    }
  }

  String _formatLastActive(AppLocalizations l10n, DateTime? dt) {
    if (dt == null) return l10n.activeNow;
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 2) return l10n.activeNow;
    if (diff.inMinutes < 60) return l10n.minutesShortAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.hoursShortAgo(diff.inHours);
    if (diff.inDays < 7) return l10n.daysShortAgo(diff.inDays);
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
  }

  Future<void> _revokeSession(String uid, DeviceSession session) async {
    if (_removingIds.contains(session.deviceId)) return;
    final l10n = context.l10n;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Z.ink, width: 2),
        ),
        title: Text(
          l10n.removeDeviceTitle,
          style: Z.text(16, w: FontWeight.w800),
        ),
        content: Text(
          l10n.removeDeviceBody(session.deviceName),
          style: Z.text(13.5, color: Z.ink2, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              l10n.cancel,
              style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.remove,
              style: Z.text(13.5, w: FontWeight.w800, color: Z.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _removingIds.add(session.deviceId));

    try {
      await context.read<DeviceSessionService>().revokeSession(
        uid,
        session.deviceId,
      );
      if (!mounted) return;
      ZSnackBar.success(context, l10n.deviceRemoved(session.deviceName));
    } catch (e) {
      if (!mounted) return;
      ZSnackBar.error(context, l10n.removeDeviceFailed('$e'));
    } finally {
      if (mounted) {
        setState(() => _removingIds.remove(session.deviceId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final service = context.read<DeviceSessionService>();

    return Scaffold(
      backgroundColor: Z.canvas,
      body: StreamBuilder<List<DeviceSession>>(
        stream: service.watchSessions(uid),
        builder: (context, snapshot) {
          final sessions = snapshot.data ?? const <DeviceSession>[];

          return ZLayout.singlePane(
            context,
            ZPage(
              children: [
                ZHeader(title: l10n.activeDevicesTitle, showBack: true),
              if (snapshot.connectionState == ConnectionState.waiting &&
                  sessions.isEmpty)
                const ZCardListSkeleton(rows: 3)
              else if (sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  child: ZBlock(
                    radius: 28,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 36,
                    ),
                    child: Center(
                      child: Text(
                        l10n.noActiveDevices,
                        style: Z.text(14, w: FontWeight.w700, color: Z.ink2),
                      ),
                    ),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
                  child: Text(
                    l10n.activeDevicesHint,
                    style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  child: ZBlock(
                    radius: 28,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (int i = 0; i < sessions.length; i++) ...[
                          if (i > 0) const ZDash(),
                          _DeviceRow(
                            session: sessions[i],
                            icon: _platformIcon(sessions[i].platform),
                            lastActive: _formatLastActive(
                              l10n,
                              sessions[i].lastActiveAt,
                            ),
                            isCurrent: sessions[i].deviceId == _currentDeviceId,
                            isRemoving: _removingIds.contains(
                              sessions[i].deviceId,
                            ),
                            onRemove: () => _revokeSession(uid, sessions[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.session,
    required this.icon,
    required this.lastActive,
    required this.isCurrent,
    required this.isRemoving,
    required this.onRemove,
  });

  final DeviceSession session;
  final IconData icon;
  final String lastActive;
  final bool isCurrent;
  final bool isRemoving;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isCurrent ? Z.primarySoft : Z.surface2,
              shape: BoxShape.circle,
              border: Border.all(color: Z.outline, width: 1.5),
            ),
            child: Icon(
              icon,
              size: 22,
              color: isCurrent ? Z.onPrimarySoft : Z.ink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        session.deviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Z.text(14, w: FontWeight.w800),
                      ),
                    ),
                    if (isCurrent) ...[
                      const SizedBox(width: 6),
                      ZBadge(
                        context.l10n.thisDeviceBadge,
                        fill: Z.primarySoft,
                        color: Z.onPrimarySoft,
                        size: 10.5,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${session.osVersion} · ${session.countryCode}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                ),
                const SizedBox(height: 2),
                Text(
                  '$lastActive · ${session.provider}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(11, w: FontWeight.w600, color: Z.ink3),
                ),
              ],
            ),
          ),
          if (!isCurrent) ...[
            const SizedBox(width: 8),
            isRemoving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    onPressed: onRemove,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      color: Z.danger,
                      size: 22,
                    ),
                    tooltip: context.l10n.logOutDeviceTooltip,
                  ),
          ],
        ],
      ),
    );
  }
}
