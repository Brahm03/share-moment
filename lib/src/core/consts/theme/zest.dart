import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tones used by buttons, tiles and chips.
enum ZTone { primary, secondary, tertiary, soft, plain }

/// "Zest" design tokens (light scheme, blue seed) taken from the HTML files.
class Z {
  Z._();

  static const bg = Color(0xFFF2F7FF);
  static const surface = Color(0xFFFDFEFF);
  static const surface2 = Color(0xFFE6EEFF);
  static const surface3 = Color(0xFFD6E2F9);
  static const ink = Color(0xFF162137);
  static const ink2 = Color(0xFF565F70);
  static const ink3 = Color(0xFF8A919F);
  static const line = Color(0xFFD5DDEC);
  static const line2 = Color(0xFFE5EBF8);

  static const primary = Color(0xFF2966FF);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primarySoft = Color(0xFFDDE9FF);
  static const onPrimarySoft = Color(0xFF002EC7);
  static const secondary = Color(0xFFFF8C67);
  static const onSecondary = Color(0xFF421101);
  static const secondarySoft = Color(0xFFFFE1D7);
  static const onSecondarySoft = Color(0xFF842800);
  static const tertiary = Color(0xFF00AAB6);
  static const onTertiary = Color(0xFFFFFFFF);
  static const tertiarySoft = Color(0xFFBAF5FB);
  static const onTertiarySoft = Color(0xFF00565D);
  static const danger = Color(0xFFBE423F);
  static const inverse = Color(0xFF142958);

  static const artInk = Color(0xFF536A99);

  /// Placeholder artwork gradients (blue→peach, peach, teal, purple, blue).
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
  static TextStyle display(double size, {Color color = ink}) =>
      GoogleFonts.bricolageGrotesque(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.035,
        height: 1.05,
        color: color,
      );

  /// Plus Jakarta Sans: body copy.
  static TextStyle text(
    double size, {
    FontWeight w = FontWeight.w500,
    Color color = ink,
    double? height,
  }) => GoogleFonts.plusJakartaSans(
    fontSize: size,
    fontWeight: w,
    color: color,
    height: height,
  );

  static ThemeData theme() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: primary)
          .copyWith(primary: primary, surface: surface),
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
