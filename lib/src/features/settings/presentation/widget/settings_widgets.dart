import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/widgets/z_app_icon.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    required this.rows,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });
  final List<Widget> rows;

  /// Внешние отступы группы. По умолчанию 16 — как на отдельной странице
  /// настроек; секции страницы профиля (в том числе кнопка входа в настройки)
  /// используют 22, чтобы совпасть с остальными секциями.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Padding(
      padding: padding,
      child: ZBlock(
        radius: vk ? 16 : 28,
        lip: vk ? 0 : 4,
        child: Column(
          children: [
            for (int i = 0; i < rows.length; i++) ...[
              if (i > 0)
                vk
                    ? const Padding(
                        padding: EdgeInsets.only(left: 64, right: 14),
                        child: ZDash(),
                      )
                    : const ZDash(),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.tone,
    required this.title,
    required this.sub,
    required this.trailing,
    this.titleColor,
    this.onTap,
  });

  final IconData icon;
  final ZTone tone;
  final String title;
  final String sub;
  final Widget trailing;
  final Color? titleColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          ZIconTile(icon: icon, tone: tone),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Z.text(13.5, w: FontWeight.w800).copyWith(color: titleColor),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2, height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing,
        ],
      ),
    );

    return onTap == null
        ? content
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: content,
          );
  }
}

class SettingsValue extends StatelessWidget {
  const SettingsValue(this.value, {super.key});
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 96),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: Z.text(11.5, w: FontWeight.w700, color: Z.ink2),
          ),
        ),
        const SizedBox(width: 6),
        const ZChevron(),
      ],
    );
  }
}

Future<T?> _showZestSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext ctx) builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    constraints: ZLayout.sheetConstraints(context),
    builder: (ctx) {
      if (Z.isVk) {
        return Container(
          decoration: BoxDecoration(
            color: Z.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: Z.cardBorder, width: 0.8)),
          ),
          padding: EdgeInsets.fromLTRB(
            18,
            10,
            18,
            MediaQuery.paddingOf(ctx).bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Z.ink3.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              builder(ctx),
            ],
          ),
        );
      }
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: ZBlock(
            radius: 28,
            fill: Z.bg,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Z.outline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                builder(ctx),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Выбор оформления: системное, светлое или тёмное.
Future<void> showThemeModeSheet(
  BuildContext context, {
  required AppThemeMode current,
  required ValueChanged<AppThemeMode> onSelected,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Appearance', style: Z.display(24)),
        const SizedBox(height: 4),
        Text(
          'Choose how the app looks on this device',
          style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
        ),
        const SizedBox(height: 16),
        for (final mode in AppThemeMode.values) ...[
          Builder(
            builder: (_) {
              final selected = mode == current;
              return ZBlock(
                radius: 18,
                lip: 3,
                fill: selected ? Z.primary : Z.bg,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(mode);
                },
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: selected ? Z.onPrimary : Z.ink2,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        mode.label,
                        style: Z.text(
                          14,
                          w: FontWeight.w800,
                          color: selected ? Z.onPrimary : Z.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        ZButton(label: 'Cancel', onTap: () => Navigator.pop(ctx)),
      ],
    ),
  );
}

/// Выбор оформления приложения целиком (скин): Zest или VK.
Future<void> showAppDesignSheet(
  BuildContext context, {
  required AppSkin current,
  required ValueChanged<AppSkin> onSelected,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('App Design', style: Z.display(24)),
        const SizedBox(height: 4),
        Text(
          'Pick the overall style of the app',
          style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
        ),
        const SizedBox(height: 16),
        for (final skin in AppSkin.values) ...[
          Builder(
            builder: (_) {
              final selected = skin == current;
              return ZBlock(
                radius: Z.isVk ? 14 : 18,
                lip: Z.isVk ? 0 : 3,
                fill: selected ? Z.primarySoft : Z.bg,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  Navigator.pop(ctx);
                  onSelected(skin);
                },
                child: Row(
                  children: [
                    _SkinSwatch(skin: skin),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            skin.label,
                            style: Z.text(
                              14.5,
                              w: FontWeight.w800,
                              color: selected ? Z.onPrimarySoft : Z.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            skin.description,
                            style: Z.text(
                              11.5,
                              w: FontWeight.w600,
                              color: Z.ink2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: selected ? Z.primary : Z.ink2,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        ZButton(label: 'Cancel', onTap: () => Navigator.pop(ctx)),
      ],
    ),
  );
}

/// Мини-превью палитры скина: фон + акцент. Цвета заданы константами, чтобы
/// плитка показывала облик каждого скина независимо от текущего [Z.skin].
class _SkinSwatch extends StatelessWidget {
  const _SkinSwatch({required this.skin});

  final AppSkin skin;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color accent) = switch (skin) {
      AppSkin.zest => (const Color(0xFFF2F7FF), const Color(0xFF2966FF)),
      AppSkin.vk => (const Color(0xFFFFFFFF), const Color(0xFF0077FF)),
    };
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Z.line, width: 1.5),
      ),
      child: Center(
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),
    );
  }
}

/// Выбор режима подписей нижней навигации: «иконка + текст» или только
/// иконки. Каждый вариант сопровождается живым мини-превью дока.
Future<void> showNavLabelModeSheet(
  BuildContext context, {
  required NavLabelMode current,
  required ValueChanged<NavLabelMode> onSelected,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Bottom Navigation', style: Z.display(24)),
        const SizedBox(height: 4),
        Text(
          'Show tab names under the icons, or keep it icon-only',
          style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
        ),
        const SizedBox(height: 16),
        for (final mode in NavLabelMode.values) ...[
          Builder(
            builder: (_) {
              final selected = mode == current;
              final bool iconOnly = mode == NavLabelMode.iconOnly;
              return ZBlock(
                radius: Z.isVk ? 14 : 18,
                lip: Z.isVk ? 0 : 3,
                fill: selected ? Z.primarySoft : Z.bg,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  Navigator.pop(ctx);
                  onSelected(mode);
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            iconOnly ? 'Icons only' : 'Icons + text',
                            style: Z.text(
                              14.5,
                              w: FontWeight.w800,
                              color: selected ? Z.onPrimarySoft : Z.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            iconOnly
                                ? 'Just the glyphs — a wider, cleaner dock'
                                : 'Tab names under each icon',
                            style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2),
                          ),
                          const SizedBox(height: 10),
                          _NavLabelPreview(showLabels: !iconOnly),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: selected ? Z.primary : Z.ink2,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        ZButton(label: 'Cancel', onTap: () => Navigator.pop(ctx)),
      ],
    ),
  );
}

/// Мини-превью нижнего дока: показывает, как выглядят вкладки в выбранном
/// режиме — с подписями под иконками или только иконки.
class _NavLabelPreview extends StatelessWidget {
  const _NavLabelPreview({required this.showLabels});

  final bool showLabels;

  static const _glyphs = <ZIconGlyph>[
    ZIconGlyph.feed,
    ZIconGlyph.explore,
    ZIconGlyph.person,
    ZIconGlyph.chat,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: showLabels ? 9 : 12,
      ),
      decoration: BoxDecoration(
        color: Z.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Z.outline, width: 1.6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (int i = 0; i < _glyphs.length; i++)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ZAppIcon(
                  _glyphs[i],
                  size: 18,
                  color: i == 0 ? Z.primary : Z.ink2,
                ),
                AnimatedSize(
                  duration: Z.motionFast,
                  curve: Z.motionCurve,
                  child: showLabels
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Container(
                            width: 18,
                            height: 3,
                            decoration: BoxDecoration(
                              color: i == 0 ? Z.primary : Z.ink3,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

Future<void> showVideoQualitySheet(
  BuildContext context, {
  required VideoQuality current,
  required ValueChanged<VideoQuality> onSelected,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Video Quality', style: Z.display(24)),
        const SizedBox(height: 4),
        Text(
          'Default resolution for uploaded clips',
          style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
        ),
        const SizedBox(height: 16),
        for (final quality in VideoQuality.values) ...[
          Builder(
            builder: (_) {
              final selected = quality == current;
              return ZBlock(
                radius: 18,
                lip: 3,
                fill: selected ? Z.primary : Z.bg,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(quality);
                },
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: selected ? Z.onPrimary : Z.ink2,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        quality.label,
                        style: Z.text(
                          14,
                          w: FontWeight.w800,
                          color: selected ? Z.onPrimary : Z.ink,
                        ),
                      ),
                    ),
                    if (selected)
                      ZBadge(
                        'Active',
                        fill: Z.primarySoft,
                        color: Z.onPrimarySoft,
                        size: 11,
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        ZButton(
          label: 'Cancel',
          onTap: () => Navigator.pop(ctx),
        ),
      ],
    ),
  );
}
/// Выбор стиля фирменного логотипа — сеткой плиток с живым превью.
/// Шторка занимает около половины экрана, длинный ряд прокручивается.
Future<void> showLogoStyleSheet(
  BuildContext context, {
  required ZLogoStyle current,
  required ValueChanged<ZLogoStyle> onSelected,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => SizedBox(
      height: MediaQuery.of(ctx).size.height * 0.48,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('App Logo', style: Z.display(24)),
          const SizedBox(height: 4),
          Text(
            'Choose the logo style shown across the app',
            style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              padding: EdgeInsets.zero,
              children: [
                for (final style in ZLogoStyle.values)
                  _LogoStyleTile(
                    style: style,
                    selected: style == current,
                    onTap: () {
                      Navigator.pop(ctx);
                      onSelected(style);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ZButton(label: 'Cancel', onTap: () => Navigator.pop(ctx)),
        ],
      ),
    ),
  );
}

/// Плитка одного стиля логотипа в сетке выбора.
class _LogoStyleTile extends StatelessWidget {
  const _LogoStyleTile({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final ZLogoStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 20,
      lip: 3,
      fill: selected ? Z.primary : Z.bg,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ZLogo(size: 40, style: style),
          const SizedBox(height: 8),
          Text(
            style.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Z.text(
              10.5,
              w: FontWeight.w800,
              color: selected ? Z.onPrimary : Z.ink,
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool?> showSignOutSheet(
  BuildContext context, {
  required String handle,
}) {
  return _showZestSheet<bool>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Z.danger,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Z.outline, width: 2.2),
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sign out?', style: Z.display(24)),
                  const SizedBox(height: 2),
                  ZBadge(
                    handle,
                    fill: Z.primarySoft,
                    color: Z.onPrimarySoft,
                    size: 11,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Are you sure you want to sign out? You will need to sign in again to access your account.',
          style: Z.text(13, w: FontWeight.w600, color: Z.ink2, height: 1.4),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: ZBlock(
                radius: 18,
                lip: 3,
                padding: const EdgeInsets.symmetric(vertical: 14),
                onTap: () => Navigator.pop(ctx, false),
                child: Center(
                  child: Text('Cancel', style: Z.text(14, w: FontWeight.w800)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ZBlock(
                radius: 18,
                lip: 3,
                fill: Z.danger,
                padding: const EdgeInsets.symmetric(vertical: 14),
                onTap: () => Navigator.pop(ctx, true),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.logout_rounded, size: 17, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(
                      'Sign out',
                      style: Z.text(14, w: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> showConnectedAccountsSheet(
  BuildContext context, {
  required List<LinkedProviderInfo> providers,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Connected Accounts', style: Z.display(24)),
        const SizedBox(height: 14),
        if (providers.isEmpty)
          Text(
            'No connected accounts found.',
            style: Z.text(13, w: FontWeight.w600, color: Z.ink2),
          )
        else
          for (final p in providers)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ZBlock(
                radius: 18,
                lip: 3,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(p.icon, size: 22, color: Z.ink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        p.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Z.text(13, w: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    ),
  );
}

Future<void> showBlockedUsersSheet(
  BuildContext context, {
  required List<BlockedUser> users,
  required ValueChanged<String> onUnblock,
}) {
  return _showZestSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Blocked Users', style: Z.display(24)),
        const SizedBox(height: 14),
        if (users.isEmpty)
          Text(
            'No blocked users.',
            style: Z.text(13, w: FontWeight.w600, color: Z.ink2),
          )
        else
          for (final u in users)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ZBlock(
                radius: 18,
                lip: 3,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.name, style: Z.text(13.5, w: FontWeight.w800)),
                          Text(
                            u.handle,
                            style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2),
                          ),
                        ],
                      ),
                    ),
                    ZBlock(
                      radius: 12,
                      lip: 2,
                      fill: Z.danger,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      onTap: () {
                        onUnblock(u.id);
                        Navigator.pop(ctx);
                      },
                      child: Text(
                        'Unblock',
                        style: Z.text(12, w: FontWeight.w800, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    ),
  );
}