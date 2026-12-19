import 'dart:ui' show DisplayFeature, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

/// Класс ширины окна. Пороги совпадают с гайдлайнами Material 3:
/// `< 600` — компактный (телефон), `600..839` — средний (складной/планшет
/// в портрете), `>= 840` — расширенный (планшет в ландшафте).
enum ZScreenClass { compact, medium, expanded }

/// Адаптивная раскладка Setlog.
///
/// Хелперы читают [MediaQuery] и (при наличии) разрывы экрана
/// ([MediaQueryData.displayFeatures]) — петлю складных телефонов и физический
/// зазор двухэкранных устройств. На обычных телефонах всё возвращает
/// «телефонные» значения, поэтому вызывать их можно безусловно, не ломая
/// текущий мобильный интерфейс.
class ZLayout {
  const ZLayout._();

  /// С какого размера включаем «широкий» режим (навбар-рейл, центрирование).
  static const double wideBreakpoint = 680;

  /// Ширина по умолчанию для левой панели на планшете без петли.
  static const double defaultTabletStartWidth = 380;

  static double widthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static ZScreenClass classOf(BuildContext context) {
    final double width = widthOf(context);
    if (width >= 840) return ZScreenClass.expanded;
    if (width >= 600) return ZScreenClass.medium;
    return ZScreenClass.compact;
  }

  static bool isCompact(BuildContext context) =>
      classOf(context) == ZScreenClass.compact;

  /// Вертикальная петля (сгиб), разделяющая дисплей на левую и правую
  /// половины. Возвращает прямоугольник петли в координатах [MediaQuery] или
  /// `null`, если вертикального разрыва нет. Вырезы камеры игнорируются —
  /// они уже учтены в [MediaQuery.padding].
  static Rect? verticalHingeOf(BuildContext context) {
    final List<DisplayFeature> features =
        MediaQuery.of(context).displayFeatures;
    for (final DisplayFeature feature in features) {
      if (feature.type == DisplayFeatureType.cutout) continue;
      final Rect bounds = feature.bounds;
      if (bounds.width <= 0 && bounds.height <= 0) continue;
      // Вертикальный разрыв выше, чем шире: экран делится слева-направо.
      if (bounds.height >= bounds.width) return bounds;
    }
    return null;
  }

  static bool hasHinge(BuildContext context) => verticalHingeOf(context) != null;

  /// Ширина левой панели ровно до физического шва (минус уже занятый слева
  /// [ZLeadingInsetScope]). `null`, если вертикальной петли нет.
  ///
  /// Удобно, чтобы удержать однопанельные экраны (настройки, списки и т.п.)
  /// целиком на одной половине, не давая контенту пересекать шов.
  static double? hingeStartWidth(BuildContext context) {
    final Rect? hinge = verticalHingeOf(context);
    if (hinge == null) return null;
    return (hinge.left - ZLeadingInsetScope.of(context)).clamp(
      0.0,
      double.infinity,
    );
  }

  /// «Широкий» режим: планшет или двухэкранное устройство с петлёй.
  static bool isWide(BuildContext context) =>
      widthOf(context) >= wideBreakpoint || hasHinge(context);

  /// Планшет (широкий экран БЕЗ вертикальной петли) — можно центрировать
  /// одноколоночный контент.
  static bool isTablet(BuildContext context) =>
      widthOf(context) >= wideBreakpoint && !hasHinge(context);

  /// Сколько колонок в сетке моментов подходит под ширину [paneWidth]
  /// (по умолчанию — ширина всего экрана).
  static int gridColumns(BuildContext context, {double? paneWidth}) {
    final double w = paneWidth ?? widthOf(context);
    if (w < 520) return 3;
    if (w <= 820) return 4;
    return 5;
  }

  /// Центрирует одноколоночный контент на широких экранах.
  ///
  /// ВНИМАНИЕ: никогда не применять к контенту, который должен пересекать
  /// вертикальную петлю — там используйте [ZTwoPane].
  static Widget centeredConstrained(
    BuildContext context,
    Widget child,
    double maxWidth,
  ) {
    if (widthOf(context) <= maxWidth) return child;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }

  /// Ограничения для модальных bottom-sheet: на планшетах лист не должен
  /// растягиваться на всю ширину — прижимаем к аккуратной колонке [maxWidth].
  /// На телефонах возвращает `null` (лист занимает всю ширину, как раньше).
  static BoxConstraints? sheetConstraints(
    BuildContext context, {
    double maxWidth = 540,
  }) {
    if (widthOf(context) <= maxWidth) return null;
    return BoxConstraints(maxWidth: maxWidth);
  }

  /// Удерживает однопанельный контент (настройки, списки, формы) в рамках
  /// одной половины широких экранов:
  /// * двухэкранный режим — прижимает к левой панели до физического шва, чтобы
  ///   контент не пересекал сгиб;
  /// * планшет без петли — центрирует в колонке [maxWidth];
  /// * телефон — отдаёт контент без изменений.
  static Widget singlePane(
    BuildContext context,
    Widget child, {
    double maxWidth = 680,
  }) {
    final double? startWidth = hingeStartWidth(context);
    if (startWidth != null) {
      return Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: startWidth, child: child),
      );
    }
    return centeredConstrained(context, child, maxWidth);
  }
}

/// Сообщает потомкам, сколько места слева уже занято (например, левым рейлом
/// навигации). [ZTwoPane] вычитает это значение из координаты петли, чтобы
/// зазор совпал с физическим швом экрана пиксель-в-пиксель.
class ZLeadingInsetScope extends InheritedWidget {
  const ZLeadingInsetScope({
    super.key,
    required this.inset,
    required super.child,
  });

  final double inset;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZLeadingInsetScope>()?.inset ??
      0;

  @override
  bool updateShouldNotify(ZLeadingInsetScope oldWidget) =>
      oldWidget.inset != inset;
}

/// Двухпанельный каркас для планшетов и двухэкранных устройств.
///
/// Три режима (по [MediaQuery] контекста):
/// * телефон — рендерится только [startPane] (штатная мобильная навигация);
/// * планшет без петли — [Row] из левой панели фиксированной ширины и правой
///   ([VerticalDivider] между ними);
/// * двухэкранный — [Row] из левой панели ровно до физической петли, точного
///   зазора-[SizedBox] под петлю и правой панели. Так ни один элемент не
///   попадает под сгиб.
class ZTwoPane extends StatelessWidget {
  const ZTwoPane({
    super.key,
    required this.startPane,
    required this.endPane,
    this.tabletStartWidth = ZLayout.defaultTabletStartWidth,
    this.leadingInset,
    this.showDivider = true,
  });

  /// Левая панель (список / основная половина).
  final Widget startPane;

  /// Правая панель (детали / вторичная половина).
  final Widget endPane;

  /// Ширина левой панели на планшете без петли.
  final double tabletStartWidth;

  /// Ширина, уже занятая слева (например, рейлом навигации) — вычитается из
  /// координат петли, чтобы зазор совпал с физическим швом пиксель-в-пиксель.
  /// Если не задано, берётся из [ZLeadingInsetScope].
  final double? leadingInset;

  /// Рисовать ли [VerticalDivider] на планшете без петли.
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final Rect? hinge = ZLayout.verticalHingeOf(context);
    final double leading = leadingInset ?? ZLeadingInsetScope.of(context);

    if (hinge != null) {
      final double startWidth = (hinge.left - leading).clamp(
        0.0,
        double.infinity,
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: startWidth, child: startPane),
          SizedBox(width: hinge.width),
          Expanded(child: endPane),
        ],
      );
    }

    if (ZLayout.widthOf(context) < ZLayout.wideBreakpoint) {
      return startPane;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: tabletStartWidth, child: startPane),
        if (showDivider) VerticalDivider(width: 1, thickness: 1, color: Z.line2),
        Expanded(child: endPane),
      ],
    );
  }
}
