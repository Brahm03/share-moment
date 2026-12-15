import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/notification/presentation/screens/notifications_screen.dart';
import 'package:share_moment/src/features/notification/repository/notification_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({
    super.key,
    this.onTap,
    this.compact = false,
  });

  final VoidCallback? onTap;

  /// Компактный режим (36×36, стиль [ProfileAppBarBadge]) для шапки профиля.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final uid = context.select<AuthBloc, String>(
      (bloc) => bloc.state is AuthAuthenticated
          ? (bloc.state as AuthAuthenticated).user.uid
          : FirebaseAuth.instance.currentUser?.uid ?? '',
    );
    final repo = context.read<NotificationRepository>();

    void handleTap() {
      if (onTap != null) {
        onTap!();
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      );
    }

    Widget buildButton() {
      if (!compact) {
        return ZIconButton(
          icon: Icons.notifications_none,
          onTap: handleTap,
        );
      }
      final vk = Z.isVk;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Z.hapticTap();
          handleTap();
        },
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: vk
                ? Z.surface2.withValues(alpha: 0.92)
                : Z.surface.withValues(alpha: 0.94),
            shape: vk ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: vk ? BorderRadius.circular(11) : null,
            border: Border.all(
              color: vk ? Z.glassBorder : Z.outline,
              width: vk ? 0.9 : 1.8,
            ),
            boxShadow: vk
                ? null
                : [
                    BoxShadow(
                      color: Z.outline.withValues(alpha: 0.22),
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
          ),
          child: Icon(Icons.notifications_none, size: 18, color: Z.ink),
        ),
      );
    }

    if (uid.isEmpty) {
      return buildButton();
    }

    return StreamBuilder<List<AppNotification>>(
      stream: repo.watchNotifications(uid),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <AppNotification>[];
        final unreadCount = items.where((e) => !e.isRead).length;
        final badgeText = unreadCount > 99 ? '99+' : '$unreadCount';

        return Stack(
          clipBehavior: Clip.none,
          children: [
            buildButton(),
            if (unreadCount > 0)
              Positioned(
                top: -4,
                right: -4,
                child: IgnorePointer(
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Z.isVk ? Z.secondary : Z.danger,
                      borderRadius: BorderRadius.circular(999),
                      border: Z.isVk
                          ? Border.all(color: Z.surface, width: 1.5)
                          : Border.all(color: Z.outline, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      badgeText,
                      style: Z.text(
                        10,
                        w: FontWeight.w800,
                        color: Z.onPrimary,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}