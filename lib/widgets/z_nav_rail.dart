import 'package:flutter/material.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/widgets/z_app_icon.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Боковая навигация для широких экранов: развёрнутых складных телефонов
/// (Galaxy Z Fold), планшетов и двухэкранных устройств (Surface Duo).
///
/// На таких экранах нижний док [ZDock] растягивается на всю ширину и выглядит
/// неуместно: полоса навигации во всю ширину планшета читается хуже, чем
/// компактная колонка сбоку. [ZNavRail] — вертикальный аналог дока: те же
/// вкладки (Feed / Explore / Chat / Profile) и та же кнопка публикации «+»,
/// только собранные в столбец у левого края.
///
/// Решение о показе рейла принимает `Shell`: на обычных телефонах остаётся
/// нижний док и рейл не строится.
class ZNavRail extends StatelessWidget {
  const ZNavRail({
    super.key,
    required this.index,
    required this.onChanged,
    required this.onCompose,
    this.onReselect,
    this.showLabels = true,
  });

  /// Активная вкладка (0 — Feed, 1 — Explore, 2 — Profile, 3 — Chat).
  final int index;

  /// Смена вкладки.
  final ValueChanged<int> onChanged;

  /// Тап по кнопке «+» — открыть публикацию момента.
  final VoidCallback onCompose;

  /// Повторный тап по уже активной вкладке — обновить её содержимое.
  final ValueChanged<int>? onReselect;

  /// Показывать ли подписи под иконками. Когда `false` — рейл переходит в
  /// режим «только иконки» и становится уже.
  final bool showLabels;

  /// Полная ширина рейла вместе с внешними отступами.
  static double widthFor(bool showLabels) => showLabels ? 108 : 80;

  /// Порядок вкладок сверху вниз. Как и в доке, Chat идёт перед Profile, но
  /// сам индекс вкладки в `Shell` при этом не меняется.
  static const List<int> _order = [0, 1, 3, 2];

  static List<(ZIconGlyph, ZIconGlyph, String)> _itemsFor(
    AppLocalizations l10n,
  ) => [
    (ZIconGlyph.feed, ZIconGlyph.feed, l10n.navFeed),
    (ZIconGlyph.explore, ZIconGlyph.explore, l10n.navExplore),
    (ZIconGlyph.person, ZIconGlyph.person, l10n.navProfile),
    (ZIconGlyph.chat, ZIconGlyph.chat, l10n.navChat),
  ];

  @override
  Widget build(BuildContext context) {
    final items = _itemsFor(context.l10n);
    return SizedBox(
      width: widthFor(showLabels),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
          // Контейнер рейла — тот же [ZBlock], что и у карточек: на Zest-скине
          // это блок с обводкой и «губой», на vk-скине — стекло. Так рейл
          // выглядит частью системы, а не чужим элементом.
          child: ZBlock(
            radius: 30,
            lip: 3,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Column(
              children: [
                const ZLogo(size: 40),
                const SizedBox(height: 14),
                // Вкладки прокручиваются: в ландшафте телефона высоты может не
                // хватить на логотип, четыре вкладки и кнопку «+» — тогда лучше
                // скролл, чем переполнение.
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final slot in _order)
                          _ZRailItem(
                            icon: items[slot].$1,
                            activeIcon: items[slot].$2,
                            label: items[slot].$3,
                            selected: slot == index,
                            showLabels: showLabels,
                            onTap: () {
                              Z.hapticTap();
                              if (slot == index) {
                                onReselect?.call(slot);
                              } else {
                                onChanged(slot);
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                // Публикация момента — «общая» кнопка, закреплённая внизу рейла:
                // на широком экране она не мешает вкладкам и всегда под рукой.
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _ZRailCompose(onTap: onCompose),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Вертикальная вкладка рейла: иконка и (опционально) подпись, активная —
/// на фирменном акцентном фоне.
class _ZRailItem extends StatefulWidget {
  const _ZRailItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.showLabels,
    required this.onTap,
  });

  final ZIconGlyph icon;
  final ZIconGlyph activeIcon;
  final String label;
  final bool selected;
  final bool showLabels;
  final VoidCallback onTap;

  @override
  State<_ZRailItem> createState() => _ZRailItemState();
}

class _ZRailItemState extends State<_ZRailItem> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: Z.motionFast,
          curve: Z.motionSpring,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: AnimatedContainer(
              duration: Z.motionBase,
              curve: Z.motionCurve,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: widget.selected
                    ? Z.primary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: Z.motionFast,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: ZAppIcon(
                      widget.selected ? widget.activeIcon : widget.icon,
                      key: ValueKey('${widget.label}-${widget.selected}'),
                      filled: widget.selected,
                      size: 24,
                      color: widget.selected ? Z.primary : Z.ink3,
                    ),
                  ),
                  AnimatedSize(
                    duration: Z.motionBase,
                    curve: Z.motionCurve,
                    alignment: Alignment.topCenter,
                    child: widget.showLabels
                        ? Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: AnimatedDefaultTextStyle(
                              duration: Z.motionFast,
                              curve: Z.motionCurve,
                              style: Z.text(
                                11,
                                w: widget.selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: widget.selected ? Z.ink : Z.ink3,
                              ),
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                              ),
                            ),
                          )
                        : const SizedBox(width: 0, height: 0),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Кнопка публикации момента в рейле — тот же акцентный градиент, что и у «+»
/// в нижнем доке.
class _ZRailCompose extends StatefulWidget {
  const _ZRailCompose({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ZRailCompose> createState() => _ZRailComposeState();
}

class _ZRailComposeState extends State<_ZRailCompose> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Создать момент',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          Z.hapticMedium();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.9 : 1,
          duration: Z.motionFast,
          curve: Z.motionSpring,
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Z.primary, Z.tertiary],
              ),
              boxShadow: [
                BoxShadow(
                  color: Z.primary.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ZAppIcon(
              ZIconGlyph.add,
              size: 22,
              color: Z.onPrimary,
              strokeScale: 0.85,
            ),
          ),
        ),
      ),
    );
  }
}
