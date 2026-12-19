import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/widgets/z_app_icon.dart';

/// Zest signature: an ink outline and a solid "lip" under the block.
///
/// Если задан [onTap], блок становится «нажимным»: при касании он мягко
/// уменьшается, а его «лип» подгибается — как настоящая физическая кнопка
/// (единый отклик на тап для кнопок, карточек и плиток всего приложения).
class ZBlock extends StatefulWidget {
  const ZBlock({
    super.key,
    required this.child,
    this.fill,
    this.radius,
    this.padding = EdgeInsets.zero,
    this.lip = 4,
    this.border = 2,
    this.onTap,
    this.gradient,
  });

  final Widget child;

  /// Цвет заливки. `null` — токен [Z.surface] текущей темы.
  final Color? fill;

  /// Радиус скругления. `null` — токен [Z.radiusCard] текущего скина
  /// (в VK карточки более «квадратные», чем в Zest).
  final double? radius;
  final EdgeInsetsGeometry padding;
  final double lip;
  final double border;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  State<ZBlock> createState() => _ZBlockState();
}

class _ZBlockState extends State<ZBlock> {
  bool _pressed = false;
  bool _hovered = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  void _setHovered(bool value) {
    if (_hovered == value || !mounted) return;
    setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool interactive = widget.onTap != null;
    // Скин VK: чистые сквиркл-карточки без толстых обводок. Если передан
    // полупрозрачный цвет, фон под блоком размывается (BackdropFilter).
    final bool vk = Z.skin == AppSkin.vk;
    // При нажатии в Zest «лип» подгибается; в VK — мягкая тень.
    final double lip = vk ? 0 : (_pressed ? widget.lip * 0.3 : widget.lip);

    final Color fill = widget.fill ?? Z.surface;
    final double radius = widget.radius ?? Z.radiusCard;
    // Размываем только реально полупрозрачные блоки.
    final bool glassy = vk && widget.gradient == null && fill.a < 0.999;

    Widget child = widget.child;
    if (glassy) {
      child = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: Z.glassBlur, sigmaY: Z.glassBlur),
        child: child,
      );
    }

    final box = AnimatedContainer(
      duration: Z.motionFast,
      curve: Z.motionCurve,
      padding: widget.padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.gradient == null ? fill : null,
        gradient: widget.gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : widget.border,
        ),
        boxShadow: vk
            ? (widget.lip <= 0
                  ? null
                  : [
                      BoxShadow(
                        color: Z.glassShadow,
                        offset: const Offset(0, 2),
                        blurRadius: 12,
                      ),
                    ])
            : (lip <= 0
                  ? null
                  : [
                      BoxShadow(
                        color: Z.outline,
                        offset: Offset(0, lip),
                        blurRadius: 0,
                      ),
                    ]),
      ),
      child: child,
    );

    if (!interactive) return box;

    // Лёгкий микро-отклик: при наведении (десктоп/веб) блок чуть приподнимается,
    // при нажатии — слегка «продавливается». Обе анимации короткие и не влияют
    // на производительность.
    final double scale = _pressed
        ? (vk ? 0.975 : 0.965)
        : (_hovered ? 1.02 : 1);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: () {
          Z.hapticTap();
          widget.onTap?.call();
        },
        child: AnimatedScale(
          scale: scale,
          duration: Z.motionFast,
          curve: Z.motionCurve,
          child: box,
        ),
      ),
    );
  }
}

/// Лёгкая анимация появления: контент мягко проявляется и слегка поднимается
/// снизу. Используется для карточек и списков, чтобы появление элементов было
/// плавным, а не резким. Анимация одноразовая (запускается один раз при
/// построении), поэтому не влияет на производительность при скролле.
class ZFadeIn extends StatefulWidget {
  const ZFadeIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 380),
    this.offset = 14,
    this.curve = Curves.easeOutCubic,
  });

  final Widget child;

  /// Задержка перед началом анимации (для каскада появления списков).
  final Duration delay;

  /// Длительность проявления.
  final Duration duration;

  /// На сколько пикселей контент поднимается при появлении.
  final double offset;

  final Curve curve;

  @override
  State<ZFadeIn> createState() => _ZFadeInState();
}

class _ZFadeInState extends State<ZFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double t = widget.curve.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * widget.offset),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// A page body: scrollable column with the usual bottom breathing room.
///
/// Если экран находится внутри shell с плавающим доком [ZDock], снизу
/// автоматически резервируется высота дока ([ZDockInset]), чтобы последний
/// элемент не прятался за ним на устройстве любого размера.
class ZPage extends StatelessWidget {
  const ZPage({
    super.key,
    required this.children,
    this.physics,
    this.controller,
  });

  final List<Widget> children;
  final ScrollPhysics? physics;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final dockInset = ZDockInset.of(context);
    final list = ListView(
      controller: controller,
      physics: physics,
      padding: EdgeInsets.only(bottom: 28 + dockInset),
      children: children,
    );
    // Скин VK не резервирует safe-area сверху: контент идёт под статус-бар, а
    // прокручиваемое содержимое «плывёт» под шапку (она сама добавляет отступ
    // под системную зону). В Zest, как и раньше, верхний отступ сохраняется.
    if (Z.skin == AppSkin.vk) return list;
    return SafeArea(bottom: false, child: list);
  }
}

/// Обёртка над [SafeArea], зависящая от скина.
///
/// В скине VK системная зона СВЕРХУ не резервируется — как в новом дизайне VK,
/// контент идёт под статус-бар, а верхние бары ([ZHeader]) сами добавляют
/// отступ под системную зону. Нижний/боковые отступы сохраняются, чтобы жесты
/// и «домашняя» полоса не перекрывали элементы. В Zest поведение прежнее.
class ZSafeArea extends StatelessWidget {
  const ZSafeArea({
    super.key,
    required this.child,
    this.top = true,
    this.bottom = true,
    this.left = true,
    this.right = true,
  });

  final Widget child;
  final bool top;
  final bool bottom;
  final bool left;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: top && Z.skin != AppSkin.vk,
      bottom: bottom,
      left: left,
      right: right,
      child: child,
    );
  }
}

/// Прокручиваемая страница с адаптивной плавающей шапкой [header].
///
/// Шапка всегда видна вверху списка, скрывается при скролле вниз и сразу же
/// плавно выезжает обратно при малейшем скролле вверх — даже если она уже
/// полностью ушла за верхнюю границу экрана.
class ZAdaptiveHeaderPage extends StatefulWidget {
  const ZAdaptiveHeaderPage({
    super.key,
    required this.header,
    required this.children,
    this.controller,
    this.physics,
    this.onRefresh,
    this.refreshKey,
    this.onScrollNotification,
  });

  final Widget header;
  final List<Widget> children;
  final ScrollController? controller;
  final ScrollPhysics? physics;
  final Future<void> Function()? onRefresh;
  final GlobalKey<RefreshIndicatorState>? refreshKey;
  final NotificationListenerCallback<ScrollNotification>? onScrollNotification;

  @override
  State<ZAdaptiveHeaderPage> createState() => _ZAdaptiveHeaderPageState();
}

class _ZAdaptiveHeaderPageState extends State<ZAdaptiveHeaderPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  late final Animation<double> _curved = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  final GlobalKey _headerKey = GlobalKey();
  double _headerHeight = 0;
  double? _lastPixels;
  double _upAccum = 0;
  double _downAccum = 0;
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeader());
  }

  @override
  void didUpdateWidget(covariant ZAdaptiveHeaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeader());
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _measureHeader() {
    if (!mounted) return;
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final h = box.size.height;
    if ((h - _headerHeight).abs() > 0.5) {
      setState(() => _headerHeight = h);
    }
  }

  void _showHeader() {
    if (_anim.status == AnimationStatus.forward || _anim.value == 1.0) return;
    _anim.forward();
  }

  void _hideHeader() {
    if (_anim.status == AnimationStatus.reverse || _anim.value == 0.0) return;
    _anim.reverse();
  }

  bool _handleScroll(ScrollNotification notification) {
    widget.onScrollNotification?.call(notification);
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      _lastPixels = notification.metrics.pixels;
      _upAccum = 0;
      _downAccum = 0;
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final pixels = notification.metrics.pixels;
      final prev = _lastPixels ?? pixels;
      _lastPixels = pixels;
      final delta = pixels - prev;

      final isScrolledNow = pixels > 4;
      if (isScrolledNow != _scrolled) {
        setState(() => _scrolled = isScrolledNow);
      }

      if (pixels <= 8) {
        _upAccum = 0;
        _downAccum = 0;
        _showHeader();
        return false;
      }

      if (delta < 0) {
        _downAccum = 0;
        _upAccum += -delta;
        // Малейший скролл наверх (2 px) — плавно возвращаем шапку сразу,
        // даже если она уже давно ушла за экран.
        if (_upAccum >= 2.0) {
          _showHeader();
        }
      } else if (delta > 0) {
        _upAccum = 0;
        _downAccum += delta;
        final hideThreshold = (_headerHeight > 0 ? _headerHeight * 0.45 : 36.0);
        if (pixels > hideThreshold && _downAccum >= 10.0) {
          _hideHeader();
        }
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final dockInset = ZDockInset.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final vk = Z.skin == AppSkin.vk;
    final fallbackHeight = topInset + (vk ? 66.0 : 72.0);
    final effectiveTop = _headerHeight > 0 ? _headerHeight : fallbackHeight;

    final list = ListView(
      controller: widget.controller,
      physics: widget.physics,
      padding: EdgeInsets.only(top: effectiveTop, bottom: 28 + dockInset),
      children: widget.children,
    );

    final scrollable = widget.onRefresh != null
        ? RefreshIndicator(
            key: widget.refreshKey,
            edgeOffset: effectiveTop,
            onRefresh: widget.onRefresh!,
            child: list,
          )
        : list;

    final Widget headerChrome = vk
        ? widget.header
        : Container(
            padding: EdgeInsets.only(top: topInset),
            decoration: BoxDecoration(
              color: Z.bg.withValues(alpha: 0.97),
              border: _scrolled
                  ? Border(bottom: BorderSide(color: Z.line, width: 1))
                  : null,
            ),
            child: widget.header,
          );

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScroll,
      child: Stack(
        fit: StackFit.expand,
        children: [
          scrollable,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _curved,
                child: KeyedSubtree(key: _headerKey, child: headerChrome),
                builder: (context, child) {
                  final t = _curved.value;
                  return IgnorePointer(
                    ignoring: t < 0.15,
                    child: Transform.translate(
                      offset: Offset(0, -(1 - t) * effectiveTop),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Сообщает потомкам высоту плавающего дока [ZDock]. Экраны внутри shell
/// читают её через [of], чтобы зарезервировать место снизу и не прятать
/// контент за доком. Вне shell возвращает 0.
class ZDockInset extends InheritedWidget {
  const ZDockInset({super.key, required this.bottom, required super.child});

  final double bottom;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZDockInset>()?.bottom ?? 0;

  @override
  bool updateShouldNotify(ZDockInset oldWidget) => oldWidget.bottom != bottom;
}

/// Прогрессивный блюр — «градиентное» размытие фона: сильнее у одной кромки
/// и незаметно сходит на нет к противоположной. Именно так размывается контент
/// под верхним и нижним барами в новом дизайне VK: у самой кромки экрана стекло
/// матовое, а ближе к контенту блюр растворяется без резкой границы.
///
/// Техника: несколько вложенных [BackdropFilter]-полос, растущих от «сильной»
/// кромки. У сильной кромки складываются все слои и размытие максимально, у
/// слабой — лишь самый лёгкий, поэтому переход получается плавным, без швов и
/// без лишних проходов на весь экран.
class ZProgressiveBlur extends StatelessWidget {
  const ZProgressiveBlur({
    super.key,
    this.child = const SizedBox.expand(),
    this.sigma = 18,
    this.steps = 6,
    this.strongAtTop = true,
  });

  /// Содержимое, рисуемое под слоями размытия (обычно пусто или тонировка).
  final Widget child;

  /// Сила размытия у «сильной» кромки; к слабой кромке убывает до нуля.
  final double sigma;

  /// Число ступеней градиента: больше — плавнее, но дороже по слоям.
  final int steps;

  /// `true` — сильнее у верхнего края (верхний бар); `false` — у нижнего.
  final bool strongAtTop;

  @override
  Widget build(BuildContext context) {
    if (sigma <= 0) return child;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      ),
    );
  }
}

/// Pill button with outline and lip.
class ZButton extends StatelessWidget {
  const ZButton({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.tone = ZTone.plain,
    this.onTap,
    this.block = true,
    this.small = false,
  });

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final ZTone tone;
  final VoidCallback? onTap;
  final bool block;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final on = Z.on(tone);
    final fill = vk && tone == ZTone.plain ? Z.surface2 : Z.fill(tone);
    final iconSize = small ? 15.0 : 18.0;
    return ZBlock(
      radius: Z.radiusPill,
      lip: vk ? 0 : (small ? 2 : 3),
      fill: fill,
      onTap: onTap ?? () {},
      child: SizedBox(
        height: small ? 34 : (vk ? 46 : 52),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
          // Мягкая смена содержимого: при переключении «Follow ↔ Following»
          // надпись и иконка не подменяются рывком, а кросс-фейдятся.
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: Row(
              key: ValueKey<String>('$label|${icon?.codePoint}|${tone.name}'),
              mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: iconSize, color: on),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: Z.text(small ? 13 : 15, w: FontWeight.w700, color: on),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: iconSize, color: on),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon button (42px) with outline and a small lip.
class ZIconButton extends StatelessWidget {
  const ZIconButton({
    super.key,
    required this.icon,
    this.glyph,
    this.onTap,
    this.size = 42,
    this.tone = ZTone.plain,
    this.iconSize = 19,
    this.lip = 2,
  });

  final IconData icon;
  final ZIconGlyph? glyph;
  final VoidCallback? onTap;
  final double size;
  final ZTone tone;
  final double iconSize;
  final double lip;

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final vk = Z.isVk;
    final fill = vk && tone == ZTone.plain ? Z.surface2 : Z.fill(tone);
    return ZBlock(
      radius: Z.radiusPill,
      lip: vk ? 0 : lip,
      fill: fill,
      onTap: onTap ?? () {},
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: glyph == null
              ? Icon(icon, size: iconSize, color: Z.on(tone))
              : ZAppIcon(glyph!, size: iconSize, color: Z.on(tone)),
        ),
      ),
    );
  }
}

/// Small pill label ("Suggested", "Pinned", "@alexchen").
class ZBadge extends StatelessWidget {
  const ZBadge(this.label, {super.key, this.fill, this.color, this.size = 11});
  final String label;

  /// Цвет заливки. `null` — токен [Z.secondarySoft].
  final Color? fill;

  /// Цвет текста. `null` — токен [Z.onSecondarySoft].
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: vk ? 8 : 9, vertical: vk ? 3 : 2),
      decoration: BoxDecoration(
        color: fill ?? (vk ? Z.primarySoft : Z.secondarySoft),
        borderRadius: BorderRadius.circular(vk ? 8 : Z.radiusPill),
        border: vk ? null : Border.all(color: Z.outline, width: 1.5),
      ),
      child: Text(
        label,
        style: Z.text(
          size,
          w: vk ? FontWeight.w700 : FontWeight.w800,
          color: color ?? (vk ? Z.onPrimarySoft : Z.onSecondarySoft),
        ),
      ),
    );
  }
}

/// Pressed-in text field with a label above.
class ZField extends StatelessWidget {
  const ZField({
    super.key,
    this.label,
    required this.hint,
    this.icon,
    this.trailing,
    this.obscure = false,
    this.maxLines = 1,
    this.helper,
    this.controller,
    this.onTrailingTap,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
  });

  final String? label;
  final String hint;
  final IconData? icon;
  final IconData? trailing;
  final bool obscure;
  final int maxLines;
  final String? helper;
  final TextEditingController? controller;
  final VoidCallback? onTrailingTap;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!, style: Z.text(12.5, w: vk ? FontWeight.w700 : FontWeight.w800)),
          const SizedBox(height: 6),
        ],
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: maxLines > 1 ? 12 : 0,
          ),
          constraints: BoxConstraints(minHeight: vk ? 46 : 50),
          decoration: BoxDecoration(
            color: vk ? Z.surface2 : Z.surface,
            borderRadius: BorderRadius.circular(Z.radiusField),
            border: Border.all(
              color: errorText != null
                  ? Z.danger
                  : (vk ? Z.line : Z.ink),
              width: vk ? 1 : 2,
            ),
          ),
          child: Row(
            crossAxisAlignment: maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: Z.ink2),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscure,
                  maxLines: maxLines,
                  keyboardType: keyboardType,
                  textInputAction: textInputAction,
                  onSubmitted: onSubmitted,
                  style: Z.text(14, w: FontWeight.w600),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: Z.text(14, color: Z.ink3),
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
              if (trailing != null)
                onTrailingTap != null
                    ? GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onTrailingTap,
                        child: Icon(trailing, size: 18, color: Z.ink2),
                      )
                    : Icon(trailing, size: 18, color: Z.ink2),
            ],
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: Z.text(11.5, w: FontWeight.w700, color: Z.danger),
          ),
        ] else if (helper != null) ...[
          const SizedBox(height: 6),
          Text(helper!, style: Z.text(11.5, color: Z.ink3)),
        ],
      ],
    );
  }
}

// Tappable field in ZField style with border color change on press.
class ZSelectField extends StatefulWidget {
  const ZSelectField({
    super.key,
    this.label,
    required this.hint,
    this.value,
    this.icon,
    this.trailing,
    this.helper,
    this.errorText,
    this.onTap,
    this.borderColor,
    this.pressedBorderColor,
    this.fillColor,
  });

  final String? label;
  final String hint;
  final String? value;
  final IconData? icon;
  final IconData? trailing;
  final String? helper;
  final String? errorText;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? pressedBorderColor;
  final Color? fillColor;

  @override
  State<ZSelectField> createState() => _ZSelectFieldState();
}

class _ZSelectFieldState extends State<ZSelectField> {
  bool _isPressed = false;

  Color get _borderColor {
    if (widget.errorText != null) return Z.danger;
    if (_isPressed) {
      return widget.pressedBorderColor ?? Z.primary;
    }
    return widget.borderColor ?? Z.outline;
  }

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final hasValue = widget.value != null && widget.value!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(widget.label!, style: Z.text(12.5, w: vk ? FontWeight.w700 : FontWeight.w800)),
          const SizedBox(height: 6),
        ],
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) {
            setState(() => _isPressed = false);
            Z.hapticTap();
            widget.onTap?.call();
          },
          onTapCancel: () => setState(() => _isPressed = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            constraints: BoxConstraints(minHeight: vk ? 46 : 50),
            decoration: BoxDecoration(
              color: widget.fillColor ?? (vk ? Z.surface2 : Z.surface),
              borderRadius: BorderRadius.circular(Z.radiusField),
              border: Border.all(
                color: vk && widget.errorText == null && !_isPressed
                    ? Z.line
                    : _borderColor,
                width: vk ? 1 : 2,
              ),
            ),
            child: Row(
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 18, color: Z.ink2),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    child: Text(
                      hasValue ? widget.value! : widget.hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hasValue
                          ? Z.text(14, w: FontWeight.w600)
                          : Z.text(14, color: Z.ink3),
                    ),
                  ),
                ),
                if (widget.trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(widget.trailing, size: 18, color: Z.ink2),
                ],
              ],
            ),
          ),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.errorText!,
            style: Z.text(11.5, w: FontWeight.w700, color: Z.danger),
          ),
        ] else if (widget.helper != null) ...[
          const SizedBox(height: 6),
          Text(widget.helper!, style: Z.text(11.5, color: Z.ink3)),
        ],
      ],
    );
  }
}

/// Toggle with outline.
class ZSwitch extends StatelessWidget {
  const ZSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.skin == AppSkin.vk;
    if (vk) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Z.hapticTap();
          onChanged(!value);
        },
        child: AnimatedContainer(
          duration: Z.motionFast,
          curve: Z.motionCurve,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? Z.primary : Z.surface3,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: Z.motionFast,
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(2),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: value ? Z.primary : Z.primarySoft,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Z.outline, width: 2),
        ),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: Z.surface,
            shape: BoxShape.circle,
            border: Border.all(color: Z.outline, width: 2),
          ),
        ),
      ),
    );
  }
}

/// Avatar placeholder (pastel fill + person glyph).
///
/// В скине VK форма квадратная со скруглением — как в редизайне «Контент в
/// квадрате»; в Zest остаётся круглой.
///
/// Если задан [photoUrl], вместо глифа показывается фото профиля.
class ZAvatar extends StatelessWidget {
  const ZAvatar({super.key, this.size = 48, this.tone = 0, this.photoUrl});
  final double size;
  final int tone;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.skin == AppSkin.vk;
    final String? photo =
        (photoUrl != null && photoUrl!.trim().isNotEmpty)
            ? photoUrl
            : null;
    final Widget glyph = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: Z.artInk,
    );
    final Widget content =
        photo == null
            ? glyph
            : CachedNetworkImage(
              imageUrl: photo,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorWidget: (_, _, __) => glyph,
            );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[tone % Z.avatarFills.length],
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(size * 0.28) : null,
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : (size < 32 ? 1.5 : 2),
        ),
      ),
      child:
          vk
              ? ClipRRect(
                borderRadius: BorderRadius.circular(size * 0.28),
                child: content,
              )
              : ClipOval(child: content),
    );
  }
}

/// Avatar с реальным фото профиля автора по [uid].
///
/// Если [uid] пуст — обычный [ZAvatar] (глиф). Фото берётся из
/// [UserFirestoreService].watchUser по [uid]; без фото — глиф.
class ZUserAvatar extends StatelessWidget {
  const ZUserAvatar({
    super.key,
    required this.uid,
    this.size = 28,
    this.tone = 0,
  });

  final String uid;
  final double size;
  final int tone;

  @override
  Widget build(BuildContext context) {
    if (uid.trim().isEmpty) {
      return ZAvatar(size: size, tone: tone);
    }
    return StreamBuilder<UserModel?>(
      stream: context.read<UserFirestoreService>().watchUser(uid),
      initialData: null,
      builder: (context, snapshot) {
        final String? photo = snapshot.data?.photoUrl;
        final String url = photo?.trim() ?? '';
        if (url.isEmpty) {
          return ZAvatar(size: size, tone: tone);
        }
        return ZAvatar(size: size, tone: tone, photoUrl: url);
      },
    );
  }
}

/// Gradient image placeholder with an outline and a glyph.
/// В скине VK фото растягиваются на весь экран без рамок, как в инстаграме.
/// Авторское имя выводится сверху слева на фото.
class ZMedia extends StatelessWidget {
  const ZMedia({
    super.key,
    this.aspect = 16 / 9,
    this.tone = 0,
    this.icon = Icons.landscape_outlined,
    this.radius = 20,
    this.child,
    this.height,
  });

  final double aspect;
  final int tone;
  final IconData icon;
  final double radius;
  final Widget? child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.skin == AppSkin.vk;
    
    if (vk) {
      final box = Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: Z.artGradient(tone),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, size: 34, color: Z.artInk),
            if (child != null) Positioned.fill(child: child!),
          ],
        ),
      );
      if (height != null) return SizedBox(height: height, child: box);
      return AspectRatio(aspectRatio: aspect, child: box);
    }
    
    // Zest mode: usual bordered placeholder
    final box = Container(
      decoration: BoxDecoration(
        gradient: Z.artGradient(tone),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Z.outline, width: 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, size: 34, color: Z.artInk),
          if (child != null) Positioned.fill(child: child!),
        ],
      ),
    );
    if (height != null) return SizedBox(height: height, child: box);
    return AspectRatio(aspectRatio: aspect, child: box);
  }
}

/// Brand logo — фирменный знак Setlog: чистое скруглённое изображение без
/// рамки-плитки (никаких «белых полосок» вокруг знака).
///
/// Стиль знака ([ZLogoStyle]) берётся из [style], а если он не задан — из
/// ближайшего [ZLogoStyleScope] (значение задаёт корень приложения из
/// настроек). Смена стиля проигрывается мягким кросс-фейдом.
class ZLogo extends StatelessWidget {
  const ZLogo({super.key, this.size = 64, this.rotation = 0, this.style});

  /// Сторона квадратной плитки логотипа.
  final double size;

  /// Небольшой наклон, чтобы знак «жил» как наклейка.
  final double rotation;

  /// Явный стиль знака. `null` — взять из [ZLogoStyleScope].
  final ZLogoStyle? style;

  @override
  Widget build(BuildContext context) {
    final resolved = style ?? ZLogoStyleScope.of(context);
    return Transform.rotate(
      angle: rotation,
      child: SizedBox(
        width: size,
        height: size,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.26),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: Image.asset(
              resolved.asset,
              key: ValueKey<String>(resolved.asset),
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

/// Сообщает потомкам выбранный пользователем стиль логотипа, чтобы [ZLogo]
/// менялся по всему приложению из одного места (без прямой зависимости от
/// фичи настроек). Вне scope возвращает стиль по умолчанию.
class ZLogoStyleScope extends InheritedWidget {
  const ZLogoStyleScope({super.key, required this.style, required super.child});

  final ZLogoStyle style;

  static ZLogoStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZLogoStyleScope>()?.style ??
      ZLogoStyle.defaultStyle;

  @override
  bool updateShouldNotify(ZLogoStyleScope oldWidget) =>
      oldWidget.style != style;
}

/// Dashed hairline used between list rows.
class ZDash extends StatelessWidget {
  const ZDash({super.key, this.color});

  /// Цвет штриха. `null` — токен [Z.line].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (Z.isVk) {
      return Container(
        height: 0.8,
        width: double.infinity,
        color: color ?? Z.line2,
      );
    }
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DashPainter(color ?? Z.line)),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + 5, 0), p);
      x += 9;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) => old.color != color;
}

/// Screen title row. [large] = big display title with an orange underline
/// (Explore, Settings, Profile); otherwise a compact bar.
class ZHeader extends StatelessWidget {
  const ZHeader({
    super.key,
    this.title,
    this.titleWidget,
    this.large = false,
    this.showBack = false,
    this.actions = const [],
  });

  final String? title;
  final Widget? titleWidget;
  final bool large;
  final bool showBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.isVk;
    final Widget heading =
        titleWidget ??
        (large
            ? (vk
                  ? Text(title ?? '', style: Z.display(26))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title ?? '', style: Z.display(36)),
                        const SizedBox(height: 4),
                        Transform.rotate(
                          angle: -0.04,
                          child: Container(
                            width: 46,
                            height: 7,
                            decoration: BoxDecoration(
                              color: Z.secondary,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Z.outline, width: 1.5),
                            ),
                          ),
                        ),
                      ],
                    ))
            : Text(title ?? '', style: Z.display(20)));

    final Widget row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showBack) ...[
          ZIconButton(
            icon: Icons.arrow_back,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: heading),
        ),
        for (int i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          actions[i],
        ],
      ],
    );

    // Zest: привычная строка шапки с обычными отступами.
    if (Z.skin != AppSkin.vk) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: row,
      );
    }

    // Скин VK: полноширинная верхняя панель с ровным матовым стеклом без полос.
    final double topInset = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: Z.glassBlur, sigmaY: Z.glassBlur),
        child: Container(
          decoration: BoxDecoration(
            color: Z.glass,
            border: Border(
              bottom: BorderSide(color: Z.glassBorder, width: 0.6),
            ),
          ),
          padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 10),
          child: row,
        ),
      ),
    );
  }
}

/// Search pill. Если переданы [controller] или [onChanged], поле становится
/// рабочим: текст можно читать и фильтровать результаты. Если задан [onTap]
/// (и поле не редактируемое) — тап открывает отдельный экран поиска.
class ZSearch extends StatelessWidget {
  const ZSearch({
    super.key,
    required this.hint,
    this.padding,
    this.controller,
    this.onChanged,
    this.onTap,
  });
  final String hint;
  final EdgeInsetsGeometry? padding;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final editable = controller != null || onChanged != null;
    final tappable = onTap != null && !editable;
    final field = TextField(
      controller: controller,
      onChanged: onChanged,
      readOnly: !editable,
      style: Z.text(13.5, w: FontWeight.w600),
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: hint,
        hintStyle: Z.text(13.5, w: FontWeight.w600, color: Z.ink3),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
    );
    final bool vk = Z.skin == AppSkin.vk;
    final pill = vk
        ? Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Z.surface2,
              borderRadius: BorderRadius.circular(Z.radiusField),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 19, color: Z.ink2),
                const SizedBox(width: 8),
                Expanded(child: tappable ? IgnorePointer(child: field) : field),
              ],
            ),
          )
        : ZBlock(
            radius: Z.radiusPill,
            lip: 2,
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Z.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.search, size: 17, color: Z.onPrimary),
                ),
                const SizedBox(width: 10),
                Expanded(child: tappable ? IgnorePointer(child: field) : field),
              ],
            ),
          );
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: tappable
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: pill,
            )
          : pill,
    );
  }
}

/// Floating "add" button.
class ZFab extends StatelessWidget {
  const ZFab({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: Z.radiusPill,
      lip: 3,
      fill: Z.secondary,
      onTap: onTap,
      child: SizedBox(
        width: 54,
        height: 54,
        child: Icon(Icons.add, size: 26, color: Z.onSecondary),
      ),
    );
  }
}

/// Bottom dock: Feed / Explore / [compose] / Profile / Chat.
///
/// В скине Zest это плавающая капсула с выступающей кнопкой «+». В скине VK
/// (по мотивам редизайна «Контент в квадрате») — полноширинная прозрачная
/// панель, прижатая к нижнему краю: контент прокручивается под ней и
/// размывается, а вкладки распределены равномерно и в другом порядке.
class ZDock extends StatelessWidget {
  const ZDock({
    super.key,
    required this.index,
    required this.onChanged,
    required this.onCompose,
    this.onReselect,
    this.visible = true,
    this.onDarkBackground = false,
    this.showLabels = true,
  });
  final int index;
  final ValueChanged<int> onChanged;

  /// Тап по центральной кнопке «+» — открывает экран публикации момента.
  final VoidCallback onCompose;

  /// Вызывается при тапе по уже активной вкладке — например, чтобы обновить
  /// ленту, как это делает повторный тап по «Feed» в TikTok.
  final ValueChanged<int>? onReselect;

  /// Показывать ли док в полном размере. Когда `false` — док плавно уезжает
  /// вниз и растворяется, как адаптивная панель в iOS при скролле контента.
  final bool visible;

  /// Тёмный ли фон под полупрозрачной панелью. Когда `true` — иконки и
  /// подписи дока перекрашиваются в белый, чтобы не сливаться с фоном
  /// (авто-контраст). Значение считает shell, пробуя пиксели под доком;
  /// на непрозрачный Zest-док не влияет.
  final bool onDarkBackground;

  /// Показывать ли подписи под иконками. Когда `false` — док переходит в
  /// компактный режим «только иконки»: подписи плавно сворачиваются, иконки
  /// чуть укрупняются, а сама таблетка (и панель VK) становится ниже.
  final bool showLabels;

  static const _items = <(ZIconGlyph, ZIconGlyph, String)>[
    (ZIconGlyph.feed, ZIconGlyph.feed, 'Feed'),
    (ZIconGlyph.explore, ZIconGlyph.explore, 'Explore'),
    (ZIconGlyph.person, ZIconGlyph.person, 'Profile'),
    (ZIconGlyph.chat, ZIconGlyph.chat, 'Chat'),
  ];

  /// Порядок вкладок в доке (Lumen-раскладка): «Создать» по центру, а Chat и
  /// Profile меняются местами. Используется и Zest-доком, чтобы повторить
  /// расположение элементов навбара Lumen.
  static const List<int?> _vkOrder = [0, 1, null, 3, 2];

  /// Высота панели дока Zest (без учёта системной зоны снизу).
  static const double _barHeight = 58;

  /// Высота панели в компактном режиме «только иконки». Одинакова для обоих
  /// скинов: док Zest структурно повторяет док Lumen (в т.ч. по высоте).
  static const double _iconOnlyBarHeight = 46;

  /// Высота полноширинной панели VK (без учёта системной зоны снизу).
  /// Публичная — shell резервирует по ней отступ под доком.
  static const double vkBarHeight = 58;

  /// Полная высота панели Zest (без учёта системной зоны снизу).
  static const double occupiedHeight = _barHeight;

  /// Полная высота панели Zest в компактном режиме «только иконки».
  static const double iconOnlyOccupiedHeight = _iconOnlyBarHeight;

  /// Высота панели VK в компактном режиме «только иконки».
  static const double vkIconOnlyBarHeight = _iconOnlyBarHeight;

  @override
  Widget build(BuildContext context) {
    final bool vk = Z.skin == AppSkin.vk;
    // Одна анимационная переменная `t` (1 — док виден, 0 — скрыт) управляет
    // сразу всем: сдвигом, растворением и «плотностью» панели. Благодаря общей
    // кривой док уезжает, тает и стекленеет синхронно — движение читается как
    // единое целое, а не как набор независимых твинов.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1, end: visible ? 1 : 0),
      duration: Z.motionBase,
      curve: Z.motionCurve,
      builder: (context, t, _) {
        final double clampedT = t.clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, (1 - t) * 140),
          child: IgnorePointer(
            // Пока док почти невидим, он не должен перехватывать нажатия.
            ignoring: t < 0.6,
            child: vk
                ? _buildVK(context, clampedT, onDarkBackground)
                : Opacity(opacity: clampedT, child: _buildZest(context, t)),
          ),
        );
      },
    );
  }

  /// Док скина Zest: полноширинная панель у нижнего края, полностью повторяющая
  /// расположение элементов, отступы и визуальную структуру навбара Lumen
  /// (Feed, Explore, [+], Chat, Profile), но в фирменной стилистике Zest.
  ///
  /// Панель закреплена в нижней части экрана на всех разрешениях: контент
  /// прокручивается под ней, а системную зону снизу она учитывает сама.
  ///
  /// [t] — видимость (1 — виден, 0 — скрыт). По мере скрытия панель плавно
  /// уезжает вниз и растворяется вместе с размытием фона под ней.
  Widget _buildZest(BuildContext context, double t) {
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    final double blurSigma = (1 - t) * 16;
    final Color fill = Color.lerp(
      Z.surface.withValues(alpha: 0.7),
      Z.surface,
      t,
    )!;

    final Widget barContent = Opacity(
      opacity: t,
      child: Padding(
        padding: EdgeInsets.only(bottom: safeBottom),
        child: AnimatedContainer(
          duration: Z.motionBase,
          curve: Z.motionCurve,
          height: showLabels ? _barHeight : _iconOnlyBarHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slotWidth = constraints.maxWidth / _vkOrder.length;
              // Индекс активной вкладки в 5-слотовом ряду Lumen-раскладки.
              final int activeSlot = _vkOrder.indexOf(index);
              return Stack(
                children: [
                  // Подсветка активной вкладки — плавно переезжает между
                  // слотами, повторяя поведение индикатора в Lumen.
                  if (activeSlot >= 0)
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutBack,
                      left: slotWidth * activeSlot,
                      top: 6,
                      bottom: 6,
                      width: slotWidth,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Z.primary.withValues(alpha: 0.22),
                                  Z.tertiary.withValues(alpha: 0.14),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.7),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Z.primary.withValues(alpha: 0.14),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      for (final slot in _vkOrder)
                        Expanded(
                          child: slot == null
                              ? _ZDockComposeButton(onTap: onCompose)
                              : _ZestDockItem(
                                  icon: _items[slot].$1,
                                  activeIcon: _items[slot].$2,
                                  label: _items[slot].$3,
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
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    final Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        border: Border(
          top: BorderSide(
            color: Z.line.withValues(alpha: Z.line.a * t),
            width: 0.7,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Z.outline.withValues(alpha: 0.06 * t),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: barContent,
    );

    if (blurSigma <= 0.5) return panel;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: panel,
      ),
    );
  }

  /// Док скина VK: полноширинная прозрачная панель у нижнего края. Контент
  /// прокручивается под ней и размывается ПРОГРЕССИВНО — сильнее у самой нижней
  /// кромки экрана, к контенту блюр растворяется. Иконки распределены
  /// равномерно, «Создать» — по центру.
  ///
  /// [t] — видимость дока: вместе с ней убывают и размытие, и тонировка, поэтому
  /// панель «тает» незаметно, без резкой границы и без рывка.
  ///
  /// [onDark] — фон под панелью тёмный — иконка и подпись перекрашиваются в белый
  /// (активная вкладка остаётся фирменным синим [Z.primary] — он различим на любом фоне).
  Widget _buildVK(BuildContext context, double t, bool onDark) {
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    final double blurSigma = Z.glassBlur * t;
    final Widget barContent = Opacity(
      opacity: t,
      child: Padding(
        padding: EdgeInsets.only(bottom: safeBottom),
        child: AnimatedContainer(
          duration: Z.motionBase,
          curve: Z.motionCurve,
          height: showLabels ? vkBarHeight : vkIconOnlyBarHeight,
          child: Row(
            children: [
              for (final slot in _vkOrder)
                Expanded(
                  child: slot == null
                      ? _VKComposeButton(onTap: onCompose)
                      : _VKDockItem(
                          icon: _items[slot].$1,
                          activeIcon: _items[slot].$2,
                          label: _items[slot].$3,
                          selected: slot == index,
                          showLabels: showLabels,
                          onDark: onDark,
                          onTap: () {
                            Z.hapticTap();
                            if (slot == index) {
                              onReselect?.call(slot);
                            } else {
                              onChanged(slot);
                            }
                          },
                        ),
                ),
            ],
          ),
        ),
      ),
    );

    final Widget panel = DecoratedBox(
      decoration: BoxDecoration(
        color: Z.glass.withValues(alpha: Z.glass.a * t),
        border: Border(
          top: BorderSide(
            color: Z.glassBorder.withValues(alpha: Z.glassBorder.a * t),
            width: 0.7,
          ),
        ),
      ),
      child: barContent,
    );

    if (blurSigma <= 0.5) return panel;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: panel,
      ),
    );
  }
}

/// Вкладка дока скина VK: иконка с подписью и мягкой сквиркл-подсветкой.
class _VKDockItem extends StatefulWidget {
  const _VKDockItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.showLabels,
    required this.onDark,
    required this.onTap,
  });

  final ZIconGlyph icon;
  final ZIconGlyph activeIcon;
  final String label;
  final bool selected;

  /// Показывать ли подпись под иконкой (режим «только иконки» скрывает её).
  final bool showLabels;

  /// Фон под панелью тёмный — иконка и подпись перекрашиваются в белый
  /// (активная вкладка остаётся фирменным синим).
  final bool onDark;
  final VoidCallback onTap;

  @override
  State<_VKDockItem> createState() => _VKDockItemState();
}

class _VKDockItemState extends State<_VKDockItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final activePillColor = widget.selected
        ? Z.primary.withValues(alpha: widget.onDark ? 0.24 : 0.12)
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.88 : 1,
          duration: Z.motionFast,
          curve: Z.motionCurve,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: Z.motionBase,
                curve: Z.motionCurve,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(
                  color: activePillColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AnimatedScale(
                  scale: (widget.selected ? 1.08 : 1) *
                      (widget.showLabels ? 1 : 1.14),
                  duration: Z.motionBase,
                  curve: Z.motionSpring,
                  child: AnimatedSwitcher(
                    duration: Z.motionFast,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: ZAppIcon(
                      widget.selected ? widget.activeIcon : widget.icon,
                      key: ValueKey('${widget.label}-${widget.selected}'),
                      // Активная вкладка — залитый глиф.
                      filled: widget.selected,
                      size: 22,
                      color: widget.selected
                          ? Z.primary
                          : (widget.onDark ? Colors.white : Z.ink2),
                    ),
                  ),
                ),
              ),
              AnimatedSize(
                duration: Z.motionBase,
                curve: Z.motionCurve,
                alignment: Alignment.center,
                child: widget.showLabels
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 2),
                          AnimatedDefaultTextStyle(
                            duration: Z.motionFast,
                            curve: Z.motionCurve,
                            style: Z.text(
                              10.5,
                              w: widget.selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: widget.selected
                                  ? Z.primary
                                  : (widget.onDark
                                        ? Colors.white70
                                        : Z.ink2),
                            ),
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                            ),
                          ),
                        ],
                      )
                    : const SizedBox(width: 0, height: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Квадратная кнопка «Создать» в центре дока скина VK («Контент в квадрате»).
class _VKComposeButton extends StatefulWidget {
  const _VKComposeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_VKComposeButton> createState() => _VKComposeButtonState();
}

class _VKComposeButtonState extends State<_VKComposeButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Create',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          Z.hapticMedium();
          widget.onTap();
        },
        child: Center(
          child: AnimatedScale(
            scale: _pressed ? 0.86 : 1,
            duration: Z.motionFast,
            curve: Z.motionSpring,
            child: Container(
              width: 44,
              height: 36,
              // Без `alignment` Container отдаёт иконке жёсткие ограничения
              // 44×36: она растягивается на всю кнопку, плюс становится большим
              // и сплюснутым, а `size` игнорируется.
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Z.primary,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Z.primary.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ZAppIcon(
                ZIconGlyph.add,
                size: 18,
                color: Z.onPrimary,
                strokeScale: 0.85,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Круглая кнопка «+» в центре дока: приподнята над таблеткой, с градиентом,
/// чернильной обводкой и «липом» — как остальные элементы zest.
class _ZDockComposeButton extends StatefulWidget {
  const _ZDockComposeButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ZDockComposeButton> createState() => _ZDockComposeButtonState();
}

class _ZDockComposeButtonState extends State<_ZDockComposeButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Создать момент',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: Container(
            width: 42,
            height: 42,
            // `alignment` обязателен: иначе Container растягивает иконку на всю
            // кнопку, и плюс получается крупным и жирным вместо аккуратного.
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // Без тёмной обводки и «липа»: чистый градиент с мягкой цветной
              // тенью — плюс не выглядит грузным.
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
            // Тонкий аккуратный «+», а не жирный крест.
            child: ZAppIcon(
              ZIconGlyph.add,
              size: 20,
              color: Z.onPrimary,
              strokeScale: 0.85,
            ),
          ),
        ),
      ),
    );
  }
}

/// Вкладка дока скина Zest в полноширинной Lumen-раскладке: иконка с подписью
/// и подсветкой активной вкладки. Визуальные токены Z адаптируются к скину,
/// поэтому в Zest-скинах используются фирменные градиенты и цвета.
class _ZestDockItem extends StatefulWidget {
  const _ZestDockItem({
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

  /// Показывать ли подпись под иконкой (режим «только иконки» скрывает её).
  final bool showLabels;
  final VoidCallback onTap;

  @override
  State<_ZestDockItem> createState() => _ZestDockItemState();
}

class _ZestDockItemState extends State<_ZestDockItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.88 : 1,
          duration: Z.motionFast,
          curve: Z.motionCurve,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: (widget.selected ? 1.1 : 1) *
                    (widget.showLabels ? 1 : 1.14),
                duration: Z.motionBase,
                curve: Z.motionSpring,
                child: AnimatedSwitcher(
                  duration: Z.motionFast,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: ZAppIcon(
                    widget.selected ? widget.activeIcon : widget.icon,
                    key: ValueKey('${widget.label}-${widget.selected}'),
                    filled: widget.selected,
                    size: 22,
                    color: widget.selected ? Z.primary : Z.ink3,
                  ),
                ),
              ),
              AnimatedSize(
                duration: Z.motionBase,
                curve: Z.motionCurve,
                alignment: Alignment.center,
                child: widget.showLabels
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 2),
                          AnimatedDefaultTextStyle(
                            duration: Z.motionFast,
                            curve: Z.motionCurve,
                            style: Z.text(
                              10.5,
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
                        ],
                      )
                    : const SizedBox(width: 0, height: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded-square icon tile used in settings, linked accounts, etc.
class ZIconTile extends StatelessWidget {
  const ZIconTile({
    super.key,
    required this.icon,
    this.glyph,
    this.tone = ZTone.primary,
    this.size = 38,
  });
  final IconData icon;
  final ZIconGlyph? glyph;
  final ZTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.fill(tone),
        borderRadius: BorderRadius.circular(vk ? 10 : 12),
        border: vk ? null : Border.all(color: Z.outline, width: 2),
      ),
      child: glyph == null
          ? Icon(icon, size: size * 0.52, color: Z.on(tone))
          : ZAppIcon(glyph!, size: size * 0.52, color: Z.on(tone)),
    );
  }
}

/// Small soft chevron chip used at the end of list rows.
class ZChevron extends StatelessWidget {
  const ZChevron({super.key});

  @override
  Widget build(BuildContext context) {
    if (Z.isVk) {
      return Icon(Icons.chevron_right_rounded, size: 20, color: Z.ink3);
    }
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: Z.primarySoft, shape: BoxShape.circle),
      child: Icon(Icons.chevron_right, size: 17, color: Z.onPrimarySoft),
    );
  }
}
