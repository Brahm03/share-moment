import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

enum ZSnackType { info, success, warning, error }

abstract final class ZSnackBar {
  static void show(
    BuildContext context, {
    required String message,
    String? title,
    ZSnackType type = ZSnackType.info,
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          clipBehavior: Clip.none,
          dismissDirection: DismissDirection.horizontal,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: EdgeInsets.zero,
          duration: duration,
          content: _ZSnackContent(
            message: message,
            title: title,
            type: type,
            actionLabel: actionLabel,
            onAction: () {
              messenger.hideCurrentSnackBar();
              onAction?.call();
            },
          ),
        ),
      );
  }

  static void success(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: ZSnackType.success,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void error(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: ZSnackType.error,
      duration: const Duration(seconds: 4),
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void warning(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: ZSnackType.warning,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void info(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: ZSnackType.info,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}

extension ZSnackBarContextX on BuildContext {
  void showZSnackBar({
    required String message,
    String? title,
    ZSnackType type = ZSnackType.info,
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    ZSnackBar.show(
      this,
      message: message,
      title: title,
      type: type,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  void showSuccessSnackBar(String message, {String? title}) =>
      ZSnackBar.success(this, message, title: title);

  void showErrorSnackBar(String message, {String? title}) =>
      ZSnackBar.error(this, message, title: title);

  void showWarningSnackBar(String message, {String? title}) =>
      ZSnackBar.warning(this, message, title: title);

  void showInfoSnackBar(String message, {String? title}) =>
      ZSnackBar.info(this, message, title: title);
}

class _ZSnackContent extends StatelessWidget {
  const _ZSnackContent({
    required this.message,
    required this.type,
    this.title,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? title;
  final ZSnackType type;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(type);
    final vk = Z.isVk;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: vk ? Z.surface : style.fill,
        borderRadius: BorderRadius.circular(vk ? 14 : 20),
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : 2,
        ),
        boxShadow: vk
            ? [
                BoxShadow(
                  color: Z.glassShadow,
                  offset: const Offset(0, 6),
                  blurRadius: 20,
                ),
              ]
            : [
                BoxShadow(
                  color: Z.outline,
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: style.badgeFill,
              shape: vk ? BoxShape.rectangle : BoxShape.circle,
              borderRadius: vk ? BorderRadius.circular(10) : null,
              border: vk ? null : Border.all(color: Z.outline, width: 1.5),
            ),
            child: Icon(
              style.icon,
              size: 18,
              color: style.badgeIconColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null && title!.trim().isNotEmpty) ...[
                  Text(
                    title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(
                      13.5,
                      w: FontWeight.w800,
                      color: vk ? Z.ink : style.textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(
                    13,
                    w: vk ? FontWeight.w600 : FontWeight.w700,
                    color: vk ? Z.ink2 : style.textColor,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel != null && actionLabel!.trim().isNotEmpty) ...[
            const SizedBox(width: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAction,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: style.actionFill,
                  borderRadius: BorderRadius.circular(vk ? 10 : 999),
                  border: vk ? null : Border.all(color: Z.outline, width: 1.5),
                ),
                child: Text(
                  actionLabel!,
                  style: Z.text(
                    12,
                    w: FontWeight.w800,
                    color: style.actionTextColor,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  _ZSnackStyle _styleFor(ZSnackType type) {
    switch (type) {
      case ZSnackType.success:
        return _ZSnackStyle(
          fill: Z.primarySoft,
          textColor: Z.onPrimarySoft,
          badgeFill: Z.primary,
          badgeIconColor: Z.onPrimary,
          actionFill: Z.surface,
          actionTextColor: Z.ink,
          icon: Icons.check_rounded,
        );
      case ZSnackType.error:
        return _ZSnackStyle(
          fill: Z.danger,
          textColor: Z.onPrimary,
          badgeFill: Z.surface,
          badgeIconColor: Z.danger,
          actionFill: Z.surface,
          actionTextColor: Z.ink,
          icon: Icons.error_outline_rounded,
        );
      case ZSnackType.warning:
        return _ZSnackStyle(
          fill: Z.secondarySoft,
          textColor: Z.onSecondarySoft,
          badgeFill: Z.secondary,
          badgeIconColor: Z.onSecondary,
          actionFill: Z.surface,
          actionTextColor: Z.ink,
          icon: Icons.warning_amber_rounded,
        );
      case ZSnackType.info:
        return _ZSnackStyle(
          fill: Z.surface,
          textColor: Z.ink,
          badgeFill: Z.primarySoft,
          badgeIconColor: Z.onPrimarySoft,
          actionFill: Z.primary,
          actionTextColor: Z.onPrimary,
          icon: Icons.auto_awesome,
        );
    }
  }
}

class _ZSnackStyle {
  const _ZSnackStyle({
    required this.fill,
    required this.textColor,
    required this.badgeFill,
    required this.badgeIconColor,
    required this.actionFill,
    required this.actionTextColor,
    required this.icon,
  });

  final Color fill;
  final Color textColor;
  final Color badgeFill;
  final Color badgeIconColor;
  final Color actionFill;
  final Color actionTextColor;
  final IconData icon;
}