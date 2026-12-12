import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';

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
    this.radius = 28,
    this.padding = EdgeInsets.zero,
    this.lip = 4,
    this.border = 2,
    this.onTap,
    this.gradient,
  });

  final Widget child;

  /// Цвет заливки. `null` — токен [Z.surface] текущей темы.
  final Color? fill;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double lip;
  final double border;
  final VoidCallback? onTap;
  final Gradient? gradient;

  @override
  State<ZBlock> createState() => _ZBlockState();
}

class _ZBlockState extends State<ZBlock> {
  /// Длительность отклика на нажатие — короткая, чтобы тап ощущался мгновенно.
  static const Duration _pressDuration = Duration(milliseconds: 110);

  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool interactive = widget.onTap != null;
    // При нажатии «лип» подгибается — блок будто вдавливается в поверхность.
    final double lip = _pressed ? widget.lip * 0.3 : widget.lip;

    final box = AnimatedContainer(
      duration: _pressDuration,
      curve: Curves.easeOut,
      padding: widget.padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.gradient == null ? (widget.fill ?? Z.surface) : null,
        gradient: widget.gradient,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: Z.outline, width: widget.border),
        boxShadow: lip > 0
            ? [BoxShadow(color: Z.outline, offset: Offset(0, lip), blurRadius: 0)]
            : null,
      ),
      child: widget.child,
    );

    if (!interactive) return box;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1,
        duration: _pressDuration,
        curve: Curves.easeOut,
        child: box,
      ),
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
    return SafeArea(
      bottom: false,
      child: ListView(
        controller: controller,
        physics: physics,
        padding: EdgeInsets.only(bottom: 28 + dockInset),
        children: children,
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
    final on = Z.on(tone);
    final iconSize = small ? 15.0 : 18.0;
    return ZBlock(
      radius: 999,
      lip: small ? 2 : 3,
      fill: Z.fill(tone),
      onTap: onTap ?? () {},
      child: SizedBox(
        height: small ? 34 : 52,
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
    this.onTap,
    this.size = 42,
    this.tone = ZTone.plain,
    this.iconSize = 19,
    this.lip = 2,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final ZTone tone;
  final double iconSize;
  final double lip;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 999,
      lip: lip,
      fill: Z.fill(tone),
      onTap: onTap ?? () {},
      child: SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Icon(icon, size: iconSize, color: Z.on(tone)),
        ),
      ),
    );
  }
}

/// Small pill label ("Suggested", "Pinned", "@alexchen").
class ZBadge extends StatelessWidget {
  const ZBadge(
    this.label, {
    super.key,
    this.fill,
    this.color,
    this.size = 11,
  });
  final String label;

  /// Цвет заливки. `null` — токен [Z.secondarySoft].
  final Color? fill;

  /// Цвет текста. `null` — токен [Z.onSecondarySoft].
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: fill ?? Z.secondarySoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Z.outline, width: 1.5),
      ),
      child: Text(
        label,
        style: Z.text(size, w: FontWeight.w800, color: color ?? Z.onSecondarySoft),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!, style: Z.text(12.5, w: FontWeight.w800)),
          const SizedBox(height: 6),
        ],
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: maxLines > 1 ? 12 : 0,
          ),
          constraints: const BoxConstraints(minHeight: 50),
          decoration: BoxDecoration(
            color: Z.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: errorText != null ? Z.danger : Z.ink,
              width: 2,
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
    final hasValue = widget.value != null && widget.value!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(widget.label!, style: Z.text(12.5, w: FontWeight.w800)),
          const SizedBox(height: 6),
        ],
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) {
            setState(() => _isPressed = false);
            widget.onTap?.call();
          },
          onTapCancel: () => setState(() => _isPressed = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            constraints: const BoxConstraints(minHeight: 50),
            decoration: BoxDecoration(
              color: widget.fillColor ?? Z.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _borderColor, width: 2),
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
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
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

/// Circular avatar placeholder (pastel fill + person glyph).
class ZAvatar extends StatelessWidget {
  const ZAvatar({super.key, this.size = 48, this.tone = 0});
  final double size;
  final int tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[tone % Z.avatarFills.length],
        shape: BoxShape.circle,
        border: Border.all(color: Z.outline, width: size < 32 ? 1.5 : 2),
      ),
      child: Icon(Icons.person_outline, size: size * 0.55, color: Z.artInk),
    );
  }
}

/// Gradient image placeholder with an outline and a glyph.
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

/// Brand logo — фирменный знак Setlog, оформленный как sticker: скруглённая
/// плитка с чернильной обводкой и «липом» в стиле zest.
///
/// Стиль знака ([ZLogoStyle]) берётся из [style], а если он не задан — из
/// ближайшего [ZLogoStyleScope] (значение задаёт корень приложения из
/// настроек). Смена стиля проигрывается мягким кросс-фейдом.
class ZLogo extends StatelessWidget {
  const ZLogo({
    super.key,
    this.size = 64,
    this.rotation = 0,
    this.lip = 4,
    this.style,
  });

  /// Сторона квадратной плитки логотипа.
  final double size;

  /// Небольшой наклон, чтобы знак «жил» как наклейка.
  final double rotation;

  /// Высота «липа» под плиткой.
  final double lip;

  /// Явный стиль знака. `null` — взять из [ZLogoStyleScope].
  final ZLogoStyle? style;

  @override
  Widget build(BuildContext context) {
    final resolved = style ?? ZLogoStyleScope.of(context);
    return Transform.rotate(
      angle: rotation,
      child: ZBlock(
        radius: size * 0.26,
        border: 2,
        lip: lip,
        fill: const Color(0xFFFBF7F2),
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
    );
  }
}

/// Сообщает потомкам выбранный пользователем стиль логотипа, чтобы [ZLogo]
/// менялся по всему приложению из одного места (без прямой зависимости от
/// фичи настроек). Вне scope возвращает стиль по умолчанию.
class ZLogoStyleScope extends InheritedWidget {
  const ZLogoStyleScope({
    super.key,
    required this.style,
    required super.child,
  });

  final ZLogoStyle style;

  static ZLogoStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ZLogoStyleScope>()?.style ??
      ZLogoStyle.glass;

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
    final Widget heading =
        titleWidget ??
        (large
            ? Column(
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
              )
            : Text(title ?? '', style: Z.display(20)));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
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
    final pill = ZBlock(
      radius: 999,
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
      radius: 999,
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

/// Bottom dock: Feed / Explore / [compose] / Profile / Settings.
class ZDock extends StatelessWidget {
  const ZDock({
    super.key,
    required this.index,
    required this.onChanged,
    required this.onCompose,
    this.onReselect,
  });
  final int index;
  final ValueChanged<int> onChanged;

  /// Тап по центральной кнопке «+» — открывает экран публикации момента.
  final VoidCallback onCompose;

  /// Вызывается при тапе по уже активной вкладке — например, чтобы обновить
  /// ленту, как это делает повторный тап по «Feed» в TikTok.
  final ValueChanged<int>? onReselect;

  static const _items = <(IconData, IconData, String)>[
    (Icons.movie_outlined, Icons.movie_rounded, 'Feed'),
    (Icons.explore_outlined, Icons.explore_rounded, 'Explore'),
    (Icons.person_outline, Icons.person_rounded, 'Profile'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  /// Центральный слот между «Explore» и «Profile» отдан кнопке «+».
  static const int _composeSlot = 2;

  /// Всего слотов в доке: 4 вкладки + центральный под кнопку «+».
  static const int _slots = 5;

  /// Позиция вкладки в 5-слотовом ряду (центральный слот пропускается).
  static int _slotFor(int itemIndex) =>
      itemIndex < _composeSlot ? itemIndex : itemIndex + 1;

  /// Высота самой «таблетки» дока без внешних отступов.
  static const double _barHeight = 58;

  /// Вертикальный внутренний отступ таблетки.
  static const double _barPadding = 6;

  /// Насколько кнопка «+» выступает над доком.
  static const double _composeLift = 26;

  /// Полная высота дока вместе с выступающей кнопкой «+» (без внешних
  /// отступов). Экраны под доком используют её, чтобы зарезервировать место
  /// и не уходить под плавающую навигацию.
  static const double occupiedHeight =
      _barHeight + _barPadding * 2 + _composeLift;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // Док выше своей таблетки, чтобы выступающая кнопка «+» оставалась
      // внутри границ и продолжала ловить нажатия.
      height: occupiedHeight,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ZBlock(
              radius: 999,
              lip: 3,
              padding: const EdgeInsets.symmetric(
                horizontal: 7,
                vertical: _barPadding,
              ),
              fill: Z.surface,
              child: SizedBox(
                height: _barHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotWidth = constraints.maxWidth / _slots;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutBack,
                          left: slotWidth * _slotFor(index),
                          top: 0,
                          bottom: 0,
                          width: slotWidth,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 1,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: 10,
                                  sigmaY: 10,
                                ),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Z.primary.withValues(alpha: 0.2),
                                        Z.tertiary.withValues(alpha: 0.13),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.82,
                                      ),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Z.primary.withValues(
                                          alpha: 0.12,
                                        ),
                                        blurRadius: 16,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (int i = 0; i < _items.length; i++) ...[
                              if (i == _composeSlot)
                                const Expanded(child: SizedBox.shrink()),
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  selected: i == index,
                                  label: _items[i].$3,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      if (i != index) {
                                        onChanged(i);
                                      } else {
                                        onReselect?.call(i);
                                      }
                                    },
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        AnimatedScale(
                                          scale: i == index ? 1.12 : 1,
                                          duration: const Duration(
                                            milliseconds: 340,
                                          ),
                                          curve: Curves.elasticOut,
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            transitionBuilder:
                                                (child, animation) =>
                                                    ScaleTransition(
                                                      scale: animation,
                                                      child: FadeTransition(
                                                        opacity: animation,
                                                        child: child,
                                                      ),
                                                    ),
                                            child: Icon(
                                              i == index
                                                  ? _items[i].$2
                                                  : _items[i].$1,
                                              key: ValueKey(
                                                '${_items[i].$3}-${i == index}',
                                              ),
                                              size: 21,
                                              color: i == index
                                                  ? Z.primary
                                                  : Z.ink3,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        SizedBox(
                                          height: 17,
                                          child: AnimatedDefaultTextStyle(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            style: Z.text(
                                              10.5,
                                              w: i == index
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              color: i == index
                                                  ? Z.ink
                                                  : Z.ink2,
                                            ),
                                            child: Text(
                                              _items[i].$3,
                                              maxLines: 1,
                                              softWrap: false,
                                              overflow: TextOverflow.fade,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          // Центральная кнопка «+» вынесена из ZBlock, чтобы не обрезалась
          // его скруглением, и выпирает над доком.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(child: _ZDockComposeButton(onTap: onCompose)),
          ),
        ],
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
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Z.primary, Z.tertiary],
              ),
              border: Border.all(color: Z.outline, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Z.outline,
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Z.primary.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(Icons.add_rounded, size: 30, color: Z.onPrimary),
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
    this.tone = ZTone.primary,
    this.size = 38,
  });
  final IconData icon;
  final ZTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.fill(tone),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Z.outline, width: 2),
      ),
      child: Icon(icon, size: size * 0.5, color: Z.on(tone)),
    );
  }
}

/// Small soft chevron chip used at the end of list rows.
class ZChevron extends StatelessWidget {
  const ZChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: Z.primarySoft,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.chevron_right, size: 17, color: Z.onPrimarySoft),
    );
  }
}
