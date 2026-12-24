import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';
import 'package:share_plus/share_plus.dart';

class ProfileBigAvatar extends StatelessWidget {
  const ProfileBigAvatar({
    super.key,
    this.photoUrl,
    this.onTap,
    this.size = 80,
  });
  final String? photoUrl;

  /// Если задан — по тапу открывается выбор источника фото (галерея/камера).
  final VoidCallback? onTap;

  /// Диаметр аватара. По умолчанию 80 — как на чужом профиле.
  final double size;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final radius = vk ? size * 0.28 : size / 2;
    final url = photoUrl?.trim() ?? '';
    final fallback = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: Z.artInk,
    );
    final badge = size * 0.35;

    final image = url.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, _) =>
                ShimmerBox(width: size, height: size, radius: radius),
            errorWidget: (_, _, _) => fallback,
          )
        : fallback;

    final avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[1],
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(radius) : null,
        border: Border.all(
          color: vk ? Z.surface : Z.outline,
          width: vk ? 3.5 : 2.5,
        ),
        boxShadow: vk
            ? [
                BoxShadow(
                  color: Z.glassShadow,
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: vk
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius - 2),
              child: image,
            )
          : ClipOval(child: image),
    );

    if (onTap == null) return avatar;

    return GestureDetector(
      onTap: () {
        Z.hapticTap();
        onTap?.call();
      },
      behavior: HitTestBehavior.opaque,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                color: Z.primary,
                shape: vk ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: vk ? BorderRadius.circular(badge * 0.32) : null,
                border: Border.all(color: Z.surface, width: 2.5),
              ),
              child: Icon(
                Icons.photo_camera_rounded,
                size: badge * 0.5,
                color: Z.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileUserAvatar extends StatelessWidget {
  const ProfileUserAvatar({
    super.key,
    this.photoUrl,
    this.size = 46,
    this.tone = 0,
  });

  final String? photoUrl;
  final double size;
  final int tone;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final radius = vk ? size * 0.28 : size / 2;
    final url = photoUrl?.trim() ?? '';
    final fallback = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: Z.artInk,
    );

    final image = url.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, _) =>
                ShimmerBox(width: size, height: size, radius: radius),
            errorWidget: (_, _, _) => fallback,
          )
        : fallback;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[tone.abs() % Z.avatarFills.length],
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(radius) : null,
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : 2,
        ),
      ),
      child: vk
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: image,
            )
          : ClipOval(child: image),
    );
  }
}

class ProfileStatTile extends StatelessWidget {
  const ProfileStatTile(
    this.value,
    this.label,
    this.fill,
    this.on, {
    super.key,
    this.onTap,
  });

  final String value;
  final String label;
  final Color fill;
  final Color on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 16,
      lip: 3,
      fill: fill,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Text(value, style: Z.display(18, color: on)),
          Text(
            label,
            style: Z.text(10.5, w: FontWeight.w700, color: on),
          ),
        ],
      ),
    );
  }
}

class ProfileMetricRow extends StatelessWidget {
  const ProfileMetricRow(
    this.icon,
    this.tone,
    this.label,
    this.value, {
    super.key,
  });
  final IconData icon;
  final ZTone tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Z.fill(tone),
              shape: BoxShape.circle,
              border: Border.all(color: Z.outline, width: 2),
            ),
            child: Icon(icon, size: 15, color: Z.on(tone)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: Z.text(12.5, w: FontWeight.w800)),
          ),
          Text(value, style: Z.display(26)),
        ],
      ),
    );
  }
}

/// Живой «Total Views» владельца: сумма просмотров всех его публикаций из
/// `overall`. Поток кэшируется, чтобы не переподписываться при каждом build.
class ProfileTotalViewsRow extends StatefulWidget {
  const ProfileTotalViewsRow({
    super.key,
    required this.authorUid,
    this.initialLabel = '0',
  });

  final String authorUid;

  /// Показать, пока из потока не пришло первое значение.
  final String initialLabel;

  @override
  State<ProfileTotalViewsRow> createState() => _ProfileTotalViewsRowState();
}

class _ProfileTotalViewsRowState extends State<ProfileTotalViewsRow> {
  Stream<int>? _viewsStream;

  @override
  void initState() {
    super.initState();
    _viewsStream = _createStream(widget.authorUid);
  }

  @override
  void didUpdateWidget(covariant ProfileTotalViewsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authorUid != widget.authorUid) {
      _viewsStream = _createStream(widget.authorUid);
    }
  }

  Stream<int>? _createStream(String uid) {
    if (uid.isEmpty) return null;
    return context.read<MomentRepository>().authorTotalViewsStream(uid);
  }

  @override
  Widget build(BuildContext context) {
    if (_viewsStream == null) {
      return ProfileMetricRow(
        Icons.visibility_outlined,
        ZTone.secondary,
        context.l10n.totalViewsLabel,
        widget.initialLabel,
      );
    }
    return StreamBuilder<int>(
      stream: _viewsStream,
      builder: (context, snapshot) {
        final label = snapshot.hasData
            ? formatProfileCount(snapshot.data!)
            : widget.initialLabel;
        return ProfileMetricRow(
          Icons.visibility_outlined,
          ZTone.secondary,
          context.l10n.totalViewsLabel,
          label,
        );
      },
    );
  }
}

class ProfileLinkedRow extends StatelessWidget {
  const ProfileLinkedRow(this.tone, this.icon, this.title, {super.key});
  final int tone;
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showComingSoonDialog(context, featureName: title),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: Z.artGradient(tone * 2),
                borderRadius: BorderRadius.circular(Z.isVk ? 12 : 14),
                border: Z.isVk ? null : Border.all(color: Z.outline, width: 2),
              ),
              child: Icon(icon, size: 22, color: Z.artInk),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Z.text(13.5, w: FontWeight.w800),
              ),
            ),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}

class ProfileActivityRow extends StatelessWidget {
  const ProfileActivityRow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Z.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileEventRow extends StatelessWidget {
  const ProfileEventRow(this.item, {super.key});
  final ProfileEventItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ZAvatar(size: 36, tone: item.tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
                children: [
                  TextSpan(
                    text: item.who,
                    style: Z.text(12.5, w: FontWeight.w800),
                  ),
                  TextSpan(text: ' ${item.verb} '),
                  TextSpan(
                    text: item.what,
                    style: Z.text(12.5, w: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
          Text(
            item.when,
            style: Z.text(11, w: FontWeight.w600, color: Z.ink3),
          ),
        ],
      ),
    );
  }
}

Future<void> showEditProfileSheet(
  BuildContext context, {
  required String currentName,
  required String currentBio,
  required void Function(String name, String bio) onSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: ZLayout.sheetConstraints(context),
    builder: (_) => _EditProfileSheet(
      currentName: currentName,
      currentBio: currentBio,
      onSave: onSave,
    ),
  );
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.currentName,
    required this.currentBio,
    required this.onSave,
  });

  final String currentName;
  final String currentBio;
  final void Function(String name, String bio) onSave;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.currentName);
    _bioCtrl = TextEditingController(text: widget.currentBio);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          0,
          14,
          MediaQuery.of(context).viewInsets.bottom + 14,
        ),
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
              Text(context.l10n.editProfileTitle, style: Z.display(22)),
              const SizedBox(height: 16),
              ZField(
                label: context.l10n.displayNameLabel,
                hint: context.l10n.displayNameHint,
                icon: Icons.person_outline,
                controller: _nameCtrl,
              ),
              const SizedBox(height: 12),
              ZField(
                label: context.l10n.bioLabel,
                hint: context.l10n.bioHint,
                icon: Icons.edit_outlined,
                controller: _bioCtrl,
              ),
              const SizedBox(height: 18),
              ZButton(
                label: context.l10n.saveChanges,
                tone: ZTone.primary,
                onTap: () {
                  widget.onSave(_nameCtrl.text, _bioCtrl.text);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Модальный лист выбора источника фото профиля в фирменном стиле Zest.
///
/// Возвращает выбранный [ImageSource] либо `null`, если пользователь закрыл лист.
Future<ImageSource?> showAvatarSourceSheet(BuildContext context) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.transparent,
    constraints: ZLayout.sheetConstraints(context),
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ZBlock(
          radius: 26,
          fill: Z.bg,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
              Text(context.l10n.profilePhotoTitle, style: Z.display(22)),
              const SizedBox(height: 4),
              Text(
                context.l10n.attachFileSub,
                style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
              ),
              const SizedBox(height: 16),
              _AvatarSourceAction(
                icon: Icons.photo_library_rounded,
                label: context.l10n.fromGallery,
                subtitle: context.l10n.fromGallerySub,
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              const SizedBox(height: 10),
              _AvatarSourceAction(
                icon: Icons.photo_camera_rounded,
                label: context.l10n.fromCamera,
                subtitle: context.l10n.fromCameraSub,
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AvatarSourceAction extends StatelessWidget {
  const _AvatarSourceAction({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Z.primarySoft,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Z.outline, width: 2),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Z.primary,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Z.outline, width: 2),
                ),
                child: Icon(icon, color: Z.onPrimary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Z.text(
                        15,
                        w: FontWeight.w800,
                        color: Z.onPrimarySoft,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Z.text(
                        12,
                        w: FontWeight.w600,
                        color: Z.onPrimarySoft,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Z.onPrimarySoft,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Диаметр аватара профиля. Общий для шапки (нахлёст на баннер) и отступа
/// контента под ней.
const double kProfileAvatarSize = 88;

/// Круглый бейдж кнопки действия поверх баннера (назад, поделиться, поиск…).
class ProfileAppBarBadge extends StatelessWidget {
  const ProfileAppBarBadge({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final vk = Z.isVk;
    final iconColor = Z.ink;
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                Z.hapticTap();
                onTap!();
              },
        child: vk
            ? ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Z.surface2.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: Z.glassBorder, width: 0.9),
                    ),
                    child: Icon(
                      icon,
                      size: 18,
                      color: iconColor,
                    ),
                  ),
                ),
              )
            : Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Z.surface.withValues(alpha: 0.94),
                  shape: BoxShape.circle,
                  border: Border.all(color: Z.outline, width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: Z.outline.withValues(alpha: 0.22),
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
      ),
    );
  }
}

/// Фирменный цвет обложки по умолчанию. Показывается, когда пользователь не
/// загрузил фото и не выбрал собственный цвет.
const Color kDefaultBannerColor = Color(0xFF2966FF);

/// Палитра предложенных цветов обложки. Вместо «полосок» пользователь выбирает
/// сплошной цвет — обложка профиля и нативный виджет выглядят одинаково.
const List<Color> kBannerPalette = <Color>[
  Color(0xFF2966FF),
  Color(0xFF1538FF),
  Color(0xFF00AAB6),
  Color(0xFF7A4DFF),
  Color(0xFFE6457A),
  Color(0xFFFF6B4A),
  Color(0xFFFFB020),
  Color(0xFF12B76A),
  Color(0xFF162137),
  Color(0xFF5C6675),
  Color(0xFF8B5E3C),
  Color(0xFF0B1220),
];

/// Сериализует цвет в строку `#RRGGBB` — так он хранится в Firestore и
/// передаётся в нативный виджет.
String bannerColorToHex(Color color) {
  String channel(double value) =>
      (value * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${channel(color.r)}${channel(color.g)}${channel(color.b)}'
      .toUpperCase();
}

/// Разбирает `#RRGGBB` (или `#AARRGGBB`) в [Color]. `null`, если строка пустая
/// или некорректная.
Color? bannerColorFromHex(String? hex) {
  if (hex == null) return null;
  var value = hex.trim();
  if (value.startsWith('#')) value = value.substring(1);
  if (value.length == 6) value = 'FF$value';
  if (value.length != 8) return null;
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? null : Color(parsed);
}

/// Содержимое баннера (обложки профиля): загруженное фото либо сплошной цвет.
class ProfileCoverBanner extends StatelessWidget {
  const ProfileCoverBanner({
    super.key,
    this.bannerUrl,
    this.bannerColor,
    this.onChangeBanner,
  });

  final String? bannerUrl;

  /// Цвет обложки в формате `#RRGGBB` (используется, когда нет фото).
  final String? bannerColor;
  final VoidCallback? onChangeBanner;

  @override
  Widget build(BuildContext context) {
    final url = bannerUrl?.trim() ?? '';
    final fill = bannerColorFromHex(bannerColor) ?? kDefaultBannerColor;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (url.isNotEmpty)
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => _BannerColorFill(color: fill),
            errorWidget: (_, _, error) {
              debugPrint('Profile banner image failed: $error');
              return _BannerColorFill(color: fill);
            },
          )
        else
          _BannerColorFill(color: fill),
        // Верхний скрим — под кнопки действий и компактный заголовок.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x73000000), Color(0x00000000)],
              stops: [0.0, 0.55],
            ),
          ),
        ),
        // Нижнее растворение обложки в фон страницы.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 112,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Z.bg.withValues(alpha: 0.0),
                  Z.bg.withValues(alpha: 0.55),
                  Z.bg,
                ],
                stops: const [0.0, 0.58, 1.0],
              ),
            ),
          ),
        ),
        if (onChangeBanner != null)
          Positioned(
            right: 14,
            bottom: 14,
            child: _BannerEditButton(onTap: onChangeBanner!),
          ),
      ],
    );
  }
}

/// Сплошная заливка обложки выбранным цветом — без «полосок».
class _BannerColorFill extends StatelessWidget {
  const _BannerColorFill({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => ColoredBox(color: color);
}

/// Небольшая кнопка смены обложки в углу баннера.
class _BannerEditButton extends StatelessWidget {
  const _BannerEditButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.l10n.changeCover,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.38),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.85),
              width: 1.6,
            ),
          ),
          child: const Icon(
            Icons.photo_camera_rounded,
            size: 19,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Верхняя шапка профиля: растягивающийся баннер (Cover Image) с кнопками
/// действий, который сворачивается в компактный закреплённый AppBar.
class ProfileSliverAppBar extends StatelessWidget {
  const ProfileSliverAppBar({
    super.key,
    required this.displayName,
    required this.collapsed,
    required this.collapseProgress,
    this.bannerUrl,
    this.bannerColor,
    this.photoUrl,
    this.leading,
    this.actions = const [],
    this.onChangeBanner,
    this.onAvatarTap,
  });

  final String displayName;
  final ValueListenable<bool> collapsed;
  final ValueListenable<double> collapseProgress;
  final String? bannerUrl;
  final String? bannerColor;
  final String? photoUrl;
  final Widget? leading;
  final List<Widget> actions;
  final VoidCallback? onChangeBanner;
  final VoidCallback? onAvatarTap;

  static const double _bannerHeight = 200;
  static const double _expandedHeight = _bannerHeight + kProfileAvatarSize / 2;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return ValueListenableBuilder<bool>(
      valueListenable: collapsed,
      builder: (context, isCollapsed, _) {
        return SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight: _expandedHeight,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: isCollapsed
              ? (vk ? Colors.transparent : Z.surface)
              : (vk ? Colors.transparent : Z.bg),
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: isCollapsed
              ? (Z.isDark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
              : SystemUiOverlayStyle.light,
          automaticallyImplyLeading: false,
          leading: leading,
          leadingWidth: leading == null ? null : 62,
          titleSpacing: leading == null ? 18 : 4,
          title: AnimatedOpacity(
            opacity: isCollapsed ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Z.display(19),
            ),
          ),
          flexibleSpace: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              FlexibleSpaceBar(
                collapseMode: CollapseMode.pin,
                stretchModes: const [StretchMode.zoomBackground],
                background: Padding(
                  padding: const EdgeInsets.only(
                    bottom: kProfileAvatarSize / 2,
                  ),
                  child: ProfileCoverBanner(
                    bannerUrl: bannerUrl,
                    bannerColor: bannerColor,
                    onChangeBanner: onChangeBanner,
                  ),
                ),
              ),
              IgnorePointer(
                ignoring: !isCollapsed,
                child: AnimatedOpacity(
                  opacity: isCollapsed ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: vk
                      ? ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(
                              sigmaX: Z.glassBlur,
                              sigmaY: Z.glassBlur,
                            ),
                            child: ColoredBox(color: Z.glass),
                          ),
                        )
                      : ColoredBox(color: Z.surface),
                ),
              ),
              Positioned(
                left: 20,
                bottom: 0,
                child: ValueListenableBuilder<double>(
                  valueListenable: collapseProgress,
                  builder: (context, progress, _) {
                    final opacity = (1 - progress * 1.8).clamp(0.0, 1.0);
                    return IgnorePointer(
                      ignoring: opacity < 0.05,
                      child: Opacity(
                        opacity: opacity,
                        child: ProfileBigAvatar(
                          size: kProfileAvatarSize,
                          photoUrl: photoUrl,
                          onTap: onAvatarTap,
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (actions.isNotEmpty)
                Positioned(
                  right: 20,
                  bottom: 6,
                  child: ValueListenableBuilder<double>(
                    valueListenable: collapseProgress,
                    builder: (context, progress, _) {
                      final opacity = (1 - progress * 1.8).clamp(0.0, 1.0);
                      return IgnorePointer(
                        ignoring: opacity < 0.05,
                        child: Opacity(
                          opacity: opacity,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: actions,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Имя, email и строка с bio.
class ProfileIdentityHeader extends StatelessWidget {
  const ProfileIdentityHeader({
    super.key,
    required this.displayName,
    required this.email,
    required this.bio,
    this.onEditBio,
  });

  final String displayName;
  final String email;
  final String bio;
  final VoidCallback? onEditBio;

  @override
  Widget build(BuildContext context) {
    final trimmedBio = bio.trim();
    final hasBio = trimmedBio.isNotEmpty && trimmedBio != 'Setlog Creator';
    final trimmedEmail = email.trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Z.display(26),
          ),
          const SizedBox(height: 6),
          Text(
            trimmedEmail.isEmpty ? 'Setlog' : trimmedEmail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
          ),
          if (hasBio || onEditBio != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onEditBio,
              child: Text(
                hasBio
                    ? trimmedBio
                    : 'Расскажите о себе. Нажмите, чтобы добавить описание.',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Z.text(
                  13,
                  w: hasBio ? FontWeight.w600 : FontWeight.w500,
                  color: hasBio ? Z.ink2 : Z.ink3,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Три карточки счётчиков: Uploads / Followers / Following.
class ProfileStatsRow extends StatelessWidget {
  const ProfileStatsRow({
    super.key,
    required this.uploads,
    required this.followers,
    required this.following,
    this.onFollowersTap,
    this.onFollowingTap,
  });

  final String uploads;
  final String followers;
  final String following;
  final VoidCallback? onFollowersTap;
  final VoidCallback? onFollowingTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (Z.isVk) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: ZBlock(
          radius: 16,
          lip: 0,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Row(
            children: [
              Expanded(
                child: _VkStatColumn(value: uploads, label: l10n.uploadsLabel),
              ),
              const _MetricDivider(),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onFollowersTap == null
                      ? null
                      : () {
                          Z.hapticTap();
                          onFollowersTap!();
                        },
                  child: _VkStatColumn(
                    value: followers,
                    label: l10n.followers,
                  ),
                ),
              ),
              const _MetricDivider(),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onFollowingTap == null
                      ? null
                      : () {
                          Z.hapticTap();
                          onFollowingTap!();
                        },
                  child: _VkStatColumn(
                    value: following,
                    label: l10n.following,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: ProfileStatTile(
              uploads,
              l10n.uploadsLabel,
              Z.primarySoft,
              Z.onPrimarySoft,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ProfileStatTile(
              followers,
              l10n.followers,
              Z.secondarySoft,
              Z.onSecondarySoft,
              onTap: onFollowersTap,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ProfileStatTile(
              following,
              l10n.following,
              Z.tertiarySoft,
              Z.onTertiarySoft,
              onTap: onFollowingTap,
            ),
          ),
        ],
      ),
    );
  }
}

class _VkStatColumn extends StatelessWidget {
  const _VkStatColumn({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: Z.display(18)),
        const SizedBox(height: 2),
        Text(
          label,
          style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2),
        ),
      ],
    );
  }
}

/// Компактная карточка аналитики: публикации, просмотры и (опционально)
/// вовлечённость. Поток просмотров кэшируется.
class ProfileAnalyticsCard extends StatefulWidget {
  const ProfileAnalyticsCard({
    super.key,
    required this.authorUid,
    required this.momentsLabel,
    required this.totalViewsInitial,
    this.engagementLabel,
  });

  final String authorUid;
  final String momentsLabel;
  final String totalViewsInitial;
  final String? engagementLabel;

  @override
  State<ProfileAnalyticsCard> createState() => _ProfileAnalyticsCardState();
}

class _ProfileAnalyticsCardState extends State<ProfileAnalyticsCard> {
  Stream<int>? _viewsStream;

  @override
  void initState() {
    super.initState();
    _viewsStream = _createStream(widget.authorUid);
  }

  @override
  void didUpdateWidget(covariant ProfileAnalyticsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authorUid != widget.authorUid) {
      _viewsStream = _createStream(widget.authorUid);
    }
  }

  Stream<int>? _createStream(String uid) {
    if (uid.isEmpty) return null;
    return context.read<MomentRepository>().authorTotalViewsStream(uid);
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Padding(
      padding: EdgeInsets.fromLTRB(vk ? 16 : 20, 14, vk ? 16 : 20, 0),
      child: ZBlock(
        radius: vk ? 16 : 22,
        lip: vk ? 0 : 3,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: _MiniMetric(
                icon: Icons.auto_awesome,
                tone: ZTone.primary,
                value: widget.momentsLabel,
                label: context.l10n.momentsTitle,
              ),
            ),
            const _MetricDivider(),
            Expanded(
              child: _viewsStream == null
                  ? _MiniMetric(
                      icon: Icons.visibility_outlined,
                      tone: ZTone.secondary,
                      value: widget.totalViewsInitial,
                      label: context.l10n.totalViewsLabel,
                    )
                  : StreamBuilder<int>(
                      stream: _viewsStream,
                      builder: (context, snapshot) {
                        final label = snapshot.hasData
                            ? formatProfileCount(snapshot.data!)
                            : widget.totalViewsInitial;
                        return _MiniMetric(
                          icon: Icons.visibility_outlined,
                          tone: ZTone.secondary,
                          value: label,
                          label: context.l10n.totalViewsLabel,
                        );
                      },
                    ),
            ),
            if (widget.engagementLabel != null) ...[
              const _MetricDivider(),
              Expanded(
                child: _MiniMetric(
                  icon: Icons.show_chart,
                  tone: ZTone.tertiary,
                  value: widget.engagementLabel!,
                  label: context.l10n.engagementLabel,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.icon,
    required this.tone,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final ZTone tone;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: Z.fill(tone),
            shape: Z.isVk ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: Z.isVk ? BorderRadius.circular(9) : null,
            border: Z.isVk ? null : Border.all(color: Z.outline, width: 2),
          ),
          child: Icon(icon, size: 15, color: Z.on(tone)),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Z.display(19),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Z.text(10, w: FontWeight.w700, color: Z.ink2),
        ),
      ],
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1.5,
      height: 40,
      decoration: BoxDecoration(
        color: Z.line,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

/// Заголовок секции «Moments» со счётчиком публикаций.
class ProfileMomentsHeader extends StatelessWidget {
  const ProfileMomentsHeader({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
      child: Row(
        children: [
          Text(context.l10n.momentsTitle, style: Z.display(22)),
          const SizedBox(width: 10),
          ZBadge(
            '$count',
            fill: Z.primarySoft,
            color: Z.onPrimarySoft,
            size: 11,
          ),
        ],
      ),
    );
  }
}

/// Сетка публикаций профиля (sliver).
class ProfileMomentsGrid extends StatelessWidget {
  const ProfileMomentsGrid({
    super.key,
    required this.moments,
    required this.onOpen,
    this.onLongPress,
  });

  final List<ProfileMomentItem> moments;
  final ValueChanged<int> onOpen;
  final ValueChanged<ProfileMomentItem>? onLongPress;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: vk ? 10 : 20),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          // Число колонок зависит от фактической ширины: 3 на телефоне,
          // 4 на планшете, 5 на большом экране (и корректно — внутри панели).
          final columns = ZLayout.gridColumns(
            context,
            paneWidth: constraints.crossAxisExtent,
          );
          return SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: vk ? 3 : 10,
              crossAxisSpacing: vk ? 3 : 10,
              childAspectRatio: vk ? 0.85 : 0.82,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final moment = moments[index];
              return ProfileMomentTile(
                moment: moment,
                onTap: () => onOpen(index),
                onLongPress: (onLongPress == null || moment.id.isEmpty)
                    ? null
                    : () => onLongPress!(moment),
              );
            }, childCount: moments.length),
          );
        },
      ),
    );
  }
}

class ProfileMomentTile extends StatelessWidget {
  const ProfileMomentTile({
    super.key,
    required this.moment,
    required this.onTap,
    this.onLongPress,
  });

  final ProfileMomentItem moment;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final imageUrl = moment.imageUrl?.trim() ?? '';
    final vk = Z.isVk;
    final radius = vk ? 8.0 : 16.0;

    return GestureDetector(
      onTap: () {
        Z.hapticTap();
        onTap();
      },
      onLongPress: onLongPress,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Z.surface2,
          borderRadius: BorderRadius.circular(radius),
        ),
        foregroundDecoration: vk
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: Z.outline, width: 2),
              ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ShimmerBox(radius: 0),
                errorWidget: (_, _, error) {
                  debugPrint(
                    'Profile moment image failed: '
                    'post=${moment.id}, error=$error',
                  );
                  return _MomentTileFallback(tone: moment.tone);
                },
              )
            else
              _MomentTileFallback(tone: moment.tone),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 56,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x99000000)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    moment.post.description.trim().isEmpty
                        ? context.l10n.momentSingle
                        : moment.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(11.5, w: FontWeight.w800, color: Colors.white),
                  ),
                  if (moment.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      moment.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.text(
                        9,
                        w: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (moment.post.isPrivate || moment.post.isCarousel)
              Positioned(
                top: 6,
                right: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (moment.post.isCarousel) ...[
                      const _MomentTileBadge(
                        icon: Icons.photo_library_rounded,
                      ),
                      if (moment.post.isPrivate) const SizedBox(width: 4),
                    ],
                    if (moment.post.isPrivate)
                      const _MomentTileBadge(icon: Icons.lock_outline_rounded),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Маленький круглый значок поверх миниатюры сетки (замок / мульти-фото).
class _MomentTileBadge extends StatelessWidget {
  const _MomentTileBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: Z.inverse,
        shape: BoxShape.circle,
        border: Border.all(color: Z.surface, width: 1.5),
      ),
      child: Icon(icon, size: 12, color: Z.onInverse),
    );
  }
}

class _MomentTileFallback extends StatelessWidget {
  const _MomentTileFallback({required this.tone});

  final int tone;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: Z.artGradient(tone)),
      child: Center(
        child: Icon(Icons.landscape_outlined, size: 30, color: Z.artInk),
      ),
    );
  }
}

/// Пустое состояние секции моментов профиля.
class ProfileEmptyMoments extends StatelessWidget {
  const ProfileEmptyMoments({
    super.key,
    this.title = 'Здесь появятся ваши моменты',
    this.subtitle = 'Опубликуйте первый момент кнопкой «+» внизу.',
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ZBlock(
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Row(
          children: [
            const ZIconTile(icon: Icons.auto_awesome, tone: ZTone.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Z.text(13.5, w: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Форматирует счётчики профиля в компактный вид: 12.3K, 1.2M.
String formatProfileCount(int count) {
  if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
  if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
  return '$count';
}

/// Системный шаринг профиля: имя и @handle.
Future<void> shareProfile(
  BuildContext context, {
  required String displayName,
  required String handle,
}) async {
  final name = displayName.trim();
  final rawTag = handle.trim();
  final tag = rawTag.isEmpty
      ? ''
      : (rawTag.startsWith('@') ? rawTag : '@$rawTag');

  final subject = name.isEmpty ? 'Профиль в Setlog' : name;
  final identity = [
    if (name.isNotEmpty) name,
    if (tag.isNotEmpty) tag,
  ].join(' · ');
  final text =
      '${identity.isEmpty ? 'Профиль' : identity} — профиль в Setlog';

  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: subject));
  } catch (e) {
    if (!context.mounted) return;
    ZSnackBar.error(context, 'Не удалось поделиться: $e');
  }
}

/// Лист настройки обложки профиля: загрузка фото, выбор цвета из палитры и
/// произвольный цвет.
Future<void> showBannerSheet(
  BuildContext context, {
  required String? bannerUrl,
  required String? bannerColor,
  required VoidCallback onUploadPhoto,
  required ValueChanged<String> onColorSelected,
  required VoidCallback onReset,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: ZLayout.sheetConstraints(context),
    builder: (ctx) => _BannerSheet(
      bannerUrl: bannerUrl,
      bannerColor: bannerColor,
      onUploadPhoto: () {
        Navigator.pop(ctx);
        onUploadPhoto();
      },
      onColorSelected: (hex) {
        Navigator.pop(ctx);
        onColorSelected(hex);
      },
      onReset: () {
        Navigator.pop(ctx);
        onReset();
      },
    ),
  );
}

class _BannerSheet extends StatelessWidget {
  const _BannerSheet({
    required this.bannerUrl,
    required this.bannerColor,
    required this.onUploadPhoto,
    required this.onColorSelected,
    required this.onReset,
  });

  final String? bannerUrl;
  final String? bannerColor;
  final VoidCallback onUploadPhoto;
  final ValueChanged<String> onColorSelected;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = bannerUrl != null && bannerUrl!.trim().isNotEmpty;
    final selected = bannerColorFromHex(bannerColor);
    final selectedHex = selected == null ? null : bannerColorToHex(selected);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          MediaQuery.of(context).viewInsets.bottom + 12,
        ),
        child: ZBlock(
          radius: 26,
          fill: Z.bg,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            child: SingleChildScrollView(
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
                  Text('Обложка профиля', style: Z.display(22)),
                  const SizedBox(height: 4),
                  Text(
                    'Фото или сплошной цвет — обложка появится и в виджете.',
                    style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
                  ),
                  const SizedBox(height: 16),
                  _BannerPreview(
                    bannerUrl: bannerUrl,
                    color: selected ?? kDefaultBannerColor,
                  ),
                  const SizedBox(height: 16),
                  _BannerSheetAction(
                    icon: Icons.photo_library_rounded,
                    label: hasPhoto ? 'Заменить фото' : 'Загрузить фото',
                    onTap: onUploadPhoto,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Сплошной цвет',
                    style: Z.text(13, w: FontWeight.w800, color: Z.ink2),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final color in kBannerPalette)
                        _BannerColorDot(
                          color: color,
                          selected: selectedHex == bannerColorToHex(color),
                          onTap: () => onColorSelected(bannerColorToHex(color)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _BannerSheetAction(
                    icon: Icons.colorize_rounded,
                    label: 'Свой цвет…',
                    onTap: () async {
                      final picked = await _showBannerColorPicker(
                        context,
                        selected ?? kDefaultBannerColor,
                      );
                      if (picked != null) {
                        onColorSelected(bannerColorToHex(picked));
                      }
                    },
                  ),
                  if (hasPhoto || selected != null) ...[
                    const SizedBox(height: 10),
                    _BannerSheetAction(
                      icon: Icons.restart_alt_rounded,
                      label: 'Сбросить обложку',
                      onTap: onReset,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Превью обложки: фото или сплошной цвет в скруглённой рамке.
class _BannerPreview extends StatelessWidget {
  const _BannerPreview({required this.bannerUrl, required this.color});

  final String? bannerUrl;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final url = bannerUrl?.trim() ?? '';

    return Container(
      height: 116,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Z.outline, width: 2),
      ),
      child: url.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => const SizedBox.expand(),
              errorWidget: (_, _, _) => const SizedBox.expand(),
            )
          : null,
    );
  }
}

/// Кружок цвета в палитре с галочкой для выбранного.
class _BannerColorDot extends StatelessWidget {
  const _BannerColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Z.ink : Z.outline,
            width: selected ? 3 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Z.outline,
              offset: Offset(0, selected ? 3 : 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: selected
            ? const Icon(Icons.check_rounded, size: 22, color: Colors.white)
            : null,
      ),
    );
  }
}

/// Кнопка-действие в листе обложки: иконка-плитка плюс подпись.
class _BannerSheetAction extends StatelessWidget {
  const _BannerSheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 20,
      lip: 3,
      fill: Z.surface,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Z.primarySoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Z.outline, width: 2),
            ),
            child: Icon(icon, size: 20, color: Z.onPrimarySoft),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: Z.text(14.5, w: FontWeight.w800, color: Z.ink),
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: Z.ink2, size: 22),
        ],
      ),
    );
  }
}

Future<Color?> _showBannerColorPicker(BuildContext context, Color initial) {
  return showDialog<Color>(
    context: context,
    builder: (_) => _BannerColorPickerDialog(initial: initial),
  );
}

/// Диалог произвольного цвета: живое превью, три градиентных слайдера и поле HEX.
class _BannerColorPickerDialog extends StatefulWidget {
  const _BannerColorPickerDialog({required this.initial});

  final Color initial;

  @override
  State<_BannerColorPickerDialog> createState() =>
      _BannerColorPickerDialogState();
}

class _BannerColorPickerDialogState extends State<_BannerColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final TextEditingController _hex = TextEditingController(
    text: bannerColorToHex(widget.initial).substring(1),
  );

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setFromHsv(HSVColor value) {
    setState(() {
      _hsv = value;
      _hex.text = bannerColorToHex(value.toColor()).substring(1);
    });
  }

  void _setFromHex(String raw) {
    final parsed = bannerColorFromHex(raw);
    if (parsed == null) return;
    setState(() => _hsv = HSVColor.fromColor(parsed));
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ZBlock(
        radius: 28,
        fill: Z.bg,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Свой цвет', style: Z.display(20)),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Z.outline, width: 2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: Z.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Z.outline, width: 2),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Text(
                          '#',
                          style: Z.text(15, w: FontWeight.w800, color: Z.ink2),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: TextField(
                            controller: _hex,
                            maxLength: 6,
                            textCapitalization: TextCapitalization.characters,
                            style: Z.text(15, w: FontWeight.w800),
                            decoration: const InputDecoration(
                              counterText: '',
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'RRGGBB',
                            ),
                            onChanged: _setFromHex,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _GradientSlider(
              value: _hsv.hue,
              max: 360,
              gradient: const LinearGradient(
                colors: [
                  Color(0xFFFF0000),
                  Color(0xFFFFFF00),
                  Color(0xFF00FF00),
                  Color(0xFF00FFFF),
                  Color(0xFF0000FF),
                  Color(0xFFFF00FF),
                  Color(0xFFFF0000),
                ],
              ),
              onChanged: (v) => _setFromHsv(_hsv.withHue(v)),
            ),
            _GradientSlider(
              value: _hsv.saturation,
              max: 1,
              gradient: LinearGradient(
                colors: [
                  HSVColor.fromAHSV(1, _hsv.hue, 0, _hsv.value).toColor(),
                  HSVColor.fromAHSV(1, _hsv.hue, 1, _hsv.value).toColor(),
                ],
              ),
              onChanged: (v) => _setFromHsv(_hsv.withSaturation(v)),
            ),
            _GradientSlider(
              value: _hsv.value,
              max: 1,
              gradient: LinearGradient(
                colors: [
                  HSVColor.fromAHSV(1, _hsv.hue, _hsv.saturation, 0).toColor(),
                  HSVColor.fromAHSV(1, _hsv.hue, _hsv.saturation, 1).toColor(),
                ],
              ),
              onChanged: (v) => _setFromHsv(_hsv.withValue(v)),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ZButton(
                    label: 'Отмена',
                    tone: ZTone.soft,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ZButton(
                    label: 'Готово',
                    tone: ZTone.primary,
                    icon: Icons.check_rounded,
                    onTap: () => Navigator.pop(context, color),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Слайдер с градиентной дорожкой и круглым белым бегунком.
class _GradientSlider extends StatelessWidget {
  const _GradientSlider({
    required this.value,
    required this.max,
    required this.gradient,
    required this.onChanged,
  });

  final double value;
  final double max;
  final Gradient gradient;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 16,
        trackShape: _GradientSliderTrackShape(gradient),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 11,
          elevation: 2,
        ),
        overlayShape: SliderComponentShape.noOverlay,
        thumbColor: Colors.white,
        activeTrackColor: Colors.transparent,
        inactiveTrackColor: Colors.transparent,
        disabledActiveTrackColor: Colors.transparent,
        disabledInactiveTrackColor: Colors.transparent,
      ),
      child: Slider(
        value: value.clamp(0, max),
        max: max,
        onChanged: onChanged,
      ),
    );
  }
}

/// Дорожка слайдера, залитая переданным градиентом.
class _GradientSliderTrackShape extends RoundedRectSliderTrackShape {
  const _GradientSliderTrackShape(this.gradient);

  final Gradient gradient;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final paint = Paint()..shader = gradient.createShader(rect);
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      paint,
    );
  }
}
