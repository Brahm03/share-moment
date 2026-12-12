import 'package:flutter/material.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

/// Стеклянный (liquid glass) вариант нижней навигации — альтернатива
/// классическому [ZDock] из `zest_widgets.dart`.
///
/// Реализует ту же навигацию (Feed / Explore / Profile / Settings + кнопка «+»),
/// но поверх [LiquidGlassScaffold]: панель и кнопка публикации — настоящие
/// стеклянные линзы с преломлением фона.
///
/// Возвращает целый шкафол (тело + док), т.к. пакету нужен собственный
/// [LiquidGlassScaffold], который захватывает фон под стеклом. Тело передаётся
/// уже обёрнутым в [ZDockInset], чтобы контент резервировал место под доком.
class ZGlassDock extends StatelessWidget {
  const ZGlassDock({
    super.key,
    required this.body,
    required this.index,
    required this.onChanged,
    required this.onCompose,
    this.onReselect,
    this.visible = true,
  });

  /// Содержимое таб-экранов (обычно `IndexedStack`, обёрнутый в [ZDockInset]).
  final Widget body;

  /// Активная вкладка (0..3).
  final int index;

  /// Смена вкладки.
  final ValueChanged<int> onChanged;

  /// Тап по стеклянной кнопке «+» — открыть публикацию момента.
  final VoidCallback onCompose;

  /// Повторный тап по уже активной вкладке — та же роль, что у
  /// [ZDock.onReselect]: обновить содержимое этой вкладки. Пакет такой тап
  /// игнорирует, поэтому его ловит собственный прозрачный слой (см.
  /// [_DockReselectListener]).
  final ValueChanged<int>? onReselect;

  /// Показывать ли док в полном размере. Когда `false` — док плавно
  /// сжимается, когда `true` — так же плавно возвращается к своему размеру.
  /// Используется для «подгибания» панели во время скролла.
  final bool visible;

  static const _items = <LiquidGlassTabBarItem>[
    LiquidGlassTabBarItem(
      icon: Icons.movie_outlined,
      selectedIcon: Icons.movie_rounded,
      label: 'Feed',
    ),
    LiquidGlassTabBarItem(
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
      label: 'Explore',
    ),
    LiquidGlassTabBarItem(
      icon: Icons.person_outline,
      selectedIcon: Icons.person_rounded,
      label: 'Profile',
    ),
    LiquidGlassTabBarItem(
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      label: 'Settings',
    ),
  ];

  /// Высота стеклянной таблетки-дока.
  static const double _barHeight = 68;

  /// Диаметр стеклянной кнопки «+».
  static const double _actionSize = 56;

  /// Отступ кнопки «+» от правого края экрана.
  static const double _actionMargin = 16;

  /// Зазор между доком и кнопкой «+».
  static const double _gap = 10;

  /// Отступ дока от левого края экрана.
  static const double _edge = 12;

  /// Отступ дока от низа экрана.
  static const double _barBottom = 16;

  /// До какой доли док сжимается, когда его «прячут» при скролле вниз.
  ///
  /// Уехать за нижний край нельзя: glass-morph-путь
  /// ([LiquidGlassPillMode.both]) прогоняет `margin.bottom` через
  /// `Padding` и падает с ассертом `padding.isNonNegative` на
  /// отрицательных значениях. Поэтому вместо уезда — плавное сжатие всего
  /// дока (таблетка, иконки, кнопка «+»), как «подгибание» при прокрутке.
  static const double _minScale = 0.85;

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.sizeOf(context).width;

    // Док прижимается влево и сужается так, чтобы справа осталось место под
    // кнопку «+» (её диаметр + отступ от края + зазор) — иначе «+» наезжает
    // на док и не влезает.
    final double baseBarWidth =
        (screenWidth - _edge - _actionSize - _actionMargin - _gap).clamp(
      220.0,
      520.0,
    );

    // `s` = 1 — док в полном размере, `s` = [_minScale] — сжат. Значение
    // анимируется между состояниями, поэтому и сжатие при скролле вниз, и
    // возврат к размеру при остановке/скролле вверх получаются плавными.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1, end: visible ? 1 : _minScale),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, s, _) {
        // Всю геометрию дока масштабируем одним коэффициентом `s`, чтобы он
        // сжимался как единое целое — таблетка, иконки, подписи и кнопка «+»
        // — оставаясь капсулой.
        final double barWidth = baseBarWidth * s;
        final double barHeight = _barHeight * s;
        final double actionSize = _actionSize * s;
        // Кнопка «+» приподнимается на половину разницы высот, чтобы её
        // центр совпал с центром таблетки.
        final double actionLift = (barHeight - actionSize) / 2;

        // Док сжимается к своему ЦЕНТРУ, а не к краям: по мере уменьшения
        // добавляем по половине «потерянного» размера слева и снизу, чтобы
        // центр дока оставался на месте (иначе он «уползал» бы в левый
        // нижний угол).
        final double leftMargin = _edge + (baseBarWidth - barWidth) / 2;
        final double bottomMargin = _barBottom + (_barHeight - barHeight) / 2;

        // Кнопку «+» не оставляем у края экрана, а «притягиваем» к доку:
        // её левая кромка всегда в [_gap] справа от правой кромки таблетки.
        // Так при сжатии «+» уезжает вместе с доком, а не висит в одиночку.
        final double dockRight = leftMargin + barWidth;
        final double actionRightMargin =
            screenWidth - dockRight - _gap - actionSize;

        // Геометрия ячейки активной вкладки — ровно как её считает пакет:
        // содержимое таблетки отступает от её краёв на `itemPadding`, а ширина
        // ячейки = (ширина таблетки − 2·itemPadding) / число вкладок.
        final double itemPadding = 6 * s;
        final double cellWidth = (barWidth - 2 * itemPadding) / _items.length;
        final double safeBottom = MediaQuery.paddingOf(context).bottom;

        return Stack(
          children: [
            LiquidGlassScaffold(
              backgroundColor: Z.bg,
              body: body,
              // Иконки и подписи дока подстраиваются под фон: над светлой
              // областью становятся тёмными (Z.ink), над тёмной — белыми. Так
              // они читаются на любом фоне, а не сливаются с ним. Палитру
              // задаём явно нашими токенами Zest, не полагаясь на дефолты пакета.
              adaptivity: LiquidGlassScaffoldAdaptivity(
                LiquidGlassAdaptivity(
                  contentColorOnLight: Z.ink,
                  contentColorOnDark: Colors.white,
                ),
                systemChrome: LiquidGlassSystemChrome.none,
              ),
              actionMargin: actionRightMargin,
              bottomNavigationBar: LiquidGlassTabBar(
                items: _items,
                selectedIndex: index,
                onChanged: onChanged,
                width: barWidth,
                height: barHeight,
                alignment: Alignment.bottomLeft,
                margin: EdgeInsets.only(left: leftMargin, bottom: bottomMargin),
                itemPadding: itemPadding,
                itemStyle: LiquidGlassTabItemStyle(
                  labelFontSize: 11 * s,
                  // Активная вкладка — фирменный синий акцент (Z.primary),
                  // всегда заметный на стекле. Остальные вкладки отдают цвет
                  // адаптивной палитре (см. `adaptivity`): тёмные на светлом
                  // фоне, белые на тёмном — различимы где угодно. Цвета должны
                  // различаться, иначе активную вкладку «съест» адаптивная
                  // перекраска.
                  selectedColor: Z.primary,
                  unselectedColor: Z.ink,
                  iconSize: 27 * s,
                ),
                style: LiquidGlassStyle(
                  shape: LiquidGlassShape.continuousRoundedRectangle(
                    cornerRadius: 34 * s,
                  ),
                  appearance: LiquidGlassAppearance(
                    blur: const LiquidGlassBlur(sigmaX: 35.0, sigmaY: 35.0),
                    saturation: 1.0,
                  ),
                  refraction: const LiquidGlassRefraction(distortion: 0.08),
                ),
              ),
              bottomNavigationBarAction: Padding(
                padding: EdgeInsets.only(bottom: actionLift),
                child: LiquidGlassTabBarAction(
                  icon: Icons.add_rounded,
                  size: actionSize,
                  onTap: onCompose,
                ),
              ),
            ),
            // Повторный тап по УЖЕ активной вкладке пакет игнорирует: его
            // `_animateTo` выходит на первой же строке, и `onChanged` не
            // зовётся. Поэтому такой тап ловим сами — прозрачным слоем ровно
            // над ячейкой активной вкладки.
            if (onReselect != null)
              Positioned(
                left: leftMargin + itemPadding + index * cellWidth,
                bottom: safeBottom + bottomMargin + itemPadding,
                width: cellWidth,
                height: barHeight - 2 * itemPadding,
                child: _DockReselectListener(onTap: () => onReselect!(index)),
              ),
          ],
        );
      },
    );
  }
}

/// Прозрачный слой над ячейкой активной вкладки: ловит повторный тап по ней.
///
/// Использует [Listener], а не распознаватель жестов: тот не участвует в арене
/// жестов и ничего не перехватывает, поэтому штатные жесты дока (в том числе
/// long-press-перетаскивание стеклянной пилюли) работают как раньше.
/// [HitTestBehavior.translucent] нужен, чтобы слой был виден hit-тесту, но не
/// заслонял док. Тапом считается только короткое нажатие почти без смещения.
class _DockReselectListener extends StatefulWidget {
  const _DockReselectListener({required this.onTap});

  /// Вызывается при подтверждённом тапе.
  final VoidCallback onTap;

  @override
  State<_DockReselectListener> createState() => _DockReselectListenerState();
}

class _DockReselectListenerState extends State<_DockReselectListener> {
  /// Дольше этого — уже не тап, а долгое нажатие (long-press дока).
  static const Duration _maxTapDuration = Duration(milliseconds: 350);

  /// Сильнее этого палец может уехать только скроллом, а не тапом.
  static const double _maxTapDrift = 18;

  Duration? _downAt;
  Offset? _downPosition;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _downAt = event.timeStamp;
        _downPosition = event.position;
      },
      onPointerUp: (event) {
        final Duration? downAt = _downAt;
        final Offset? downPosition = _downPosition;
        _downAt = null;
        _downPosition = null;
        if (downAt == null || downPosition == null) return;
        final bool quick = event.timeStamp - downAt <= _maxTapDuration;
        final bool steady = (event.position - downPosition).distance <=
            _maxTapDrift;
        if (quick && steady) widget.onTap();
      },
      onPointerCancel: (_) {
        _downAt = null;
        _downPosition = null;
      },
    );
  }
}
