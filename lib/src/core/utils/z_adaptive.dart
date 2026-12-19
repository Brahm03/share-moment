import 'package:flutter/widgets.dart';

/// Класс размера окна (по Material 3 window size classes).
enum ZWindowSize { compact, medium, expanded, large }

/// Адаптивность интерфейса под широкие экраны: развёрнутые складные телефоны
/// (Galaxy Z Fold), двухэкранные устройства (Surface Duo), планшеты.
///
/// Порог считается от фактически доступной ширины контента (после вычета
/// петель и разрывов экрана — см. `ZDisplayInsets`), а не от физической ширины
/// устройства: на Duo интерфейс адаптируется к своей панели, а не ко всему
/// экрану целиком.
///
/// На телефонах (узкая ширина) все методы дают «компактный» режим, поэтому
/// вёрстка обычных устройств не меняется.
class ZAdaptive {
  const ZAdaptive._();

  /// Границы классов окна по ширине в логических пикселях.
  static const double compactMax = 600;
  static const double mediumMax = 840;
  static const double expandedMax = 1200;

  /// Максимальная ширина читаемой колонки контента. На широких экранах
  /// страницы остаются центрированной колонкой вместо растягивания на всю
  /// ширину — иначе карточки и медиа становятся нечитаемо большими.
  static const double contentMaxWidth = 600;

  /// Максимальная ширина нижней навигации: на широких экранах её элементы
  /// собираются в центр, а не растягиваются по всему низу экрана.
  static const double dockMaxWidth = 560;

  static ZWindowSize sizeFor(double width) {
    if (width >= expandedMax) return ZWindowSize.large;
    if (width >= mediumMax) return ZWindowSize.expanded;
    if (width >= compactMax) return ZWindowSize.medium;
    return ZWindowSize.compact;
  }

  static ZWindowSize of(BuildContext context) =>
      sizeFor(MediaQuery.sizeOf(context).width);

  /// Широкий ли экран: планшет, развёрнутый складной или Duo. Начиная с этой
  /// ширины контент центрируется в колонку [contentMaxWidth], а сетки экранов
  /// (например Explore) могут переходить к нескольким колонкам.
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= compactMax;
}

/// Центрирует [child] в колонку шириной не больше [maxWidth] на широких
/// экранах. На узких экранах (телефоны, свёрнутый складной, одна панель Duo)
/// отдаёт [child] без изменений, поэтому вёрстка обычных устройств не меняется.
///
/// Ширину берёт из фактических ограничений ([LayoutBuilder]), а не из
/// `MediaQuery.size`, поэтому работает и при разделённом экране.
class ZContentFrame extends StatelessWidget {
  const ZContentFrame({
    super.key,
    required this.child,
    this.maxWidth = ZAdaptive.contentMaxWidth,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        if (!width.isFinite || width <= ZAdaptive.compactMax) return child;
        return Align(
          alignment: alignment,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );
      },
    );
  }
}
