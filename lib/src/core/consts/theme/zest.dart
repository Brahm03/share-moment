import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tones used by buttons, tiles and chips.
enum ZTone { primary, secondary, tertiary, soft, plain }

/// Стили фирменного логотипа, между которыми может переключаться пользователь.
///
/// Каждый стиль — это готовый квадратный ассет (full-bleed), который виджет
/// [ZLogo] вписывает в скруглённую плитку. Выбор хранится в настройках и
/// управляет логотипом по всему приложению.
enum ZLogoStyle {
  glass(
    'Glass',
    'assets/images/setlog_logo.png',
    'Глянцевый объёмный знак — фирменный стиль',
  ),
  sticker(
    'Sticker',
    'assets/images/logo_sticker.png',
    'Плотный знак с чернильной обводкой',
  ),
  neon(
    'Neon',
    'assets/images/logo_neon.png',
    'Жидкий неоновый свет на тёмном',
  ),
  mono(
    'Mono',
    'assets/images/logo_mono.png',
    'Минималистичный одноцветный знак',
  );

  const ZLogoStyle(this.label, this.asset, this.description);

  /// Короткое название стиля для интерфейса.
  final String label;

  /// Путь к квадратному изображению логотипа (full-bleed).
  final String asset;

  /// Пояснение в одну строку для экрана выбора.
  final String description;

  static ZLogoStyle fromName(String? value) {
    for (final s in ZLogoStyle.values) {
      if (s.name == value) return s;
    }
    return ZLogoStyle.glass;
  }
}

/// "Zest" design tokens.
///
/// Палитра зависит от текущей яркости [brightness], которую корень приложения
/// держит синхронизированной с выбором пользователя (см. `AppThemeMode`).
/// Светлые значения взяты из исходных HTML-макетов; тёмные — аккуратно
/// подобранные аналоги, сохраняющие характер Zest: тёмно-синие фоны, мягкие
/// синие поверхности и чуть более яркий фирменный акцент для контраста.
class Z {
  Z._();

  // ---- Текущая яркость ----------------------------------------------------
  static Brightness _brightness = Brightness.light;

  static Brightness get brightness => _brightness;

  static bool get isDark => _brightness == Brightness.dark;

  /// Задаётся корнем приложения перед сборкой дерева при смене темы.
  static set brightness(Brightness value) => _brightness = value;

  // ---- Светлая палитра ----------------------------------------------------
  static const _bgL = Color(0xFFF2F7FF);
  static const _surfaceL = Color(0xFFFDFEFF);
  static const _surface2L = Color(0xFFE6EEFF);
  static const _surface3L = Color(0xFFD6E2F9);
  static const _inkL = Color(0xFF162137);
  static const _ink2L = Color(0xFF565F70);
  static const _ink3L = Color(0xFF8A919F);
  static const _lineL = Color(0xFFD5DDEC);
  static const _line2L = Color(0xFFE5EBF8);
  static const _primary2L = Color.fromARGB(255, 21, 56, 255);
  static const _primaryL = Color(0xFF2966FF);
  static const _onPrimaryL = Color(0xFFFFFFFF);
  static const _primarySoftL = Color(0xFFDDE9FF);
  static const _onPrimarySoftL = Color(0xFF002EC7);
  static const _secondaryL = Color(0xFFFF8C67);
  static const _onSecondaryL = Color(0xFF421101);
  static const _secondarySoftL = Color(0xFFFFE1D7);
  static const _onSecondarySoftL = Color(0xFF842800);
  static const _tertiaryL = Color(0xFF00AAB6);
  static const _onTertiaryL = Color(0xFFFFFFFF);
  static const _tertiarySoftL = Color(0xFFBAF5FB);
  static const _onTertiarySoftL = Color(0xFF00565D);
  static const _dangerL = Color(0xFFBE423F);
  static const _inverseL = Color(0xFF142958);
  static const _artInkL = Color(0xFF536A99);
  static const _outlineL = Color(0xFF162137);
  static const _onInverseL = Color(0xFFFFFFFF);

  // ---- Тёмная палитра -----------------------------------------------------
  static const _bgD = Color(0xFF0E1524);
  static const _surfaceD = Color(0xFF182235);
  static const _surface2D = Color(0xFF212D45);
  static const _surface3D = Color(0xFF2A3854);
  static const _inkD = Color(0xFFECF1FB);
  static const _ink2D = Color(0xFFA6B0C4);
  static const _ink3D = Color(0xFF7C879B);
  static const _lineD = Color(0xFF2C3850);
  static const _line2D = Color(0xFF232E45);
  static const _primary2D = Color(0xFF6E93FF);
  static const _primaryD = Color(0xFF4A7CFF);
  static const _onPrimaryD = Color(0xFFFFFFFF);
  static const _primarySoftD = Color(0xFF1C2A52);
  static const _onPrimarySoftD = Color(0xFFA9C2FF);
  static const _secondaryD = Color(0xFFFF9C7C);
  static const _onSecondaryD = Color(0xFF3A1305);
  static const _secondarySoftD = Color(0xFF3B241B);
  static const _onSecondarySoftD = Color(0xFFFFBFA4);
  static const _tertiaryD = Color(0xFF2CC5D1);
  static const _onTertiaryD = Color(0xFF04262A);
  static const _tertiarySoftD = Color(0xFF113A41);
  static const _onTertiarySoftD = Color(0xFF8FE6EE);
  static const _dangerD = Color(0xFFFF6B66);
  static const _inverseD = Color(0xFFE3E9FF);
  static const _artInkD = Color(0xFFAEBBD8);
  static const _outlineD = Color(0xFF42506F);
  static const _onInverseD = Color(0xFF162137);

  static Color _pick(Color light, Color dark) => isDark ? dark : light;

  static Color get bg => _pick(_bgL, _bgD);
  static Color get surface => _pick(_surfaceL, _surfaceD);
  static Color get surface2 => _pick(_surface2L, _surface2D);
  static Color get surface3 => _pick(_surface3L, _surface3D);
  static Color get ink => _pick(_inkL, _inkD);
  static Color get ink2 => _pick(_ink2L, _ink2D);
  static Color get ink3 => _pick(_ink3L, _ink3D);
  static Color get line => _pick(_lineL, _lineD);
  static Color get line2 => _pick(_line2L, _line2D);
  static Color get primary2 => _pick(_primary2L, _primary2D);
  static Color get primary => _pick(_primaryL, _primaryD);
  static Color get onPrimary => _pick(_onPrimaryL, _onPrimaryD);
  static Color get primarySoft => _pick(_primarySoftL, _primarySoftD);
  static Color get onPrimarySoft => _pick(_onPrimarySoftL, _onPrimarySoftD);
  static Color get secondary => _pick(_secondaryL, _secondaryD);
  static Color get onSecondary => _pick(_onSecondaryL, _onSecondaryD);
  static Color get secondarySoft => _pick(_secondarySoftL, _secondarySoftD);
  static Color get onSecondarySoft => _pick(_onSecondarySoftL, _onSecondarySoftD);
  static Color get tertiary => _pick(_tertiaryL, _tertiaryD);
  static Color get onTertiary => _pick(_onTertiaryL, _onTertiaryD);
  static Color get tertiarySoft => _pick(_tertiarySoftL, _tertiarySoftD);
  static Color get onTertiarySoft => _pick(_onTertiarySoftL, _onTertiarySoftD);
  static Color get danger => _pick(_dangerL, _dangerD);
  static Color get inverse => _pick(_inverseL, _inverseD);
  static Color get artInk => _pick(_artInkL, _artInkD);

  /// Цвет контуров и «лип» (тень-подложка) блоков Zest. В светлой теме
  /// совпадает с [ink]; в тёмной — приглушённый сланец вместо белого, чтобы
  /// светлые рамки не резали глаза.
  static Color get outline => _pick(_outlineL, _outlineD);

  /// Цвет текста и иконок на [inverse]-поверхности (снекбары, выбранные чипы).
  static Color get onInverse => _pick(_onInverseL, _onInverseD);

  /// Placeholder artwork gradients (blue→peach, peach, teal, purple, blue).
  /// Декоративные заливки-заглушки: одинаково уместны в обеих темах.
  static const _art = <List<Color>>[
    [Color(0xFFB3CCFF), Color(0xFFFFC1AD)],
    [Color(0xFFFFC1AD), Color(0xFFE5A596)],
    [Color(0xFF8BDCE4), Color(0xFFB8EEF2)],
    [Color(0xFFDBC7F8), Color(0xFFB9A6E8)],
    [Color(0xFFB3CCFF), Color(0xFF93AEE8)],
  ];

  static LinearGradient artGradient(int i) {
    final c = _art[i % _art.length];
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: c,
    );
  }

  /// Avatar fills: blue, peach, teal, purple.
  static const avatarFills = <Color>[
    Color(0xFFB3CCFF),
    Color(0xFFFFC1AD),
    Color(0xFF8BDCE4),
    Color(0xFFDBC7F8),
  ];

  static Color fill(ZTone t) {
    switch (t) {
      case ZTone.primary:
        return primary;
      case ZTone.secondary:
        return secondary;
      case ZTone.tertiary:
        return tertiary;
      case ZTone.soft:
        return primarySoft;
      case ZTone.plain:
        return surface;
    }
  }

  static Color on(ZTone t) {
    switch (t) {
      case ZTone.primary:
        return onPrimary;
      case ZTone.secondary:
        return onSecondary;
      case ZTone.tertiary:
        return onTertiary;
      case ZTone.soft:
        return onPrimarySoft;
      case ZTone.plain:
        return ink;
    }
  }

  // ---- Type ---------------------------------------------------------------
  /// Bricolage Grotesque, chunky: headings and figures.
  static TextStyle display(double size, {Color? color}) =>
      GoogleFonts.bricolageGrotesque(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.035,
        height: 1.05,
        color: color ?? ink,
      );

  /// Plus Jakarta Sans: body copy.
  static TextStyle text(
    double size, {
    FontWeight w = FontWeight.w500,
    Color? color,
    double? height,
  }) => GoogleFonts.plusJakartaSans(
    fontSize: size,
    fontWeight: w,
    color: color ?? ink,
    height: height,
  );

  /// Светлая тема приложения.
  static ThemeData lightTheme() => _theme(Brightness.light);

  /// Тёмная тема приложения.
  static ThemeData darkTheme() => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final bg = dark ? _bgD : _bgL;
    final surface = dark ? _surfaceD : _surfaceL;
    final surface2 = dark ? _surface2D : _surface2L;
    final primary = dark ? _primaryD : _primaryL;
    final onPrimary = dark ? _onPrimaryD : _onPrimaryL;
    final ink = dark ? _inkD : _inkL;
    final ink2 = dark ? _ink2D : _ink2L;

    final scheme =
        ColorScheme.fromSeed(seedColor: primary, brightness: brightness)
            .copyWith(
              primary: primary,
              onPrimary: onPrimary,
              surface: surface,
              onSurface: ink,
              surfaceContainerHighest: surface2,
              onSurfaceVariant: ink2,
            );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      colorScheme: scheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _SoftFadePageTransitionsBuilder(),
          TargetPlatform.iOS: _SoftFadePageTransitionsBuilder(),
          TargetPlatform.linux: _SoftFadePageTransitionsBuilder(),
          TargetPlatform.macOS: _SoftFadePageTransitionsBuilder(),
          TargetPlatform.windows: _SoftFadePageTransitionsBuilder(),
          TargetPlatform.fuchsia: _SoftFadePageTransitionsBuilder(),
        },
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
  }
}

class _SoftFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftFadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final incoming = animation.drive(CurveTween(curve: Curves.easeInOutCubic));
    final outgoing = secondaryAnimation.drive(
      CurveTween(curve: Curves.easeInOutCubic),
    );
    final offset = Tween<Offset>(
      begin: const Offset(0.025, 0),
      end: Offset.zero,
    ).animate(incoming);

    return AnimatedBuilder(
      animation: outgoing,
      child: FadeTransition(
        opacity: incoming,
        child: SlideTransition(position: offset, child: child),
      ),
      builder: (context, transitionedChild) => Transform.scale(
        scale: 1 - 0.012 * outgoing.value,
        alignment: Alignment.center,
        child: transitionedChild,
      ),
    );
  }
}
