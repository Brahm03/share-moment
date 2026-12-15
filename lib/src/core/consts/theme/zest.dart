import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tones used by buttons, tiles and chips.
enum ZTone { primary, secondary, tertiary, soft, plain }

/// Оформление (скин) приложения целиком. Переключается пользователем в
/// настройках и меняет палитру, геометрию и анимации разом, не требуя правок
/// на отдельных экранах — все они читают токены [Z].
enum AppSkin {
  zest('Zest', 'Фирменный стиль Setlog'),
  vk('Lumen', 'Чистый авторский стиль Setlog с мягким стеклом и фокусом на моментах');

  const AppSkin(this.label, this.description);

  final String label;
  final String description;

  static AppSkin fromName(String? value) {
    for (final s in AppSkin.values) {
      if (s.name == value) return s;
    }
    // Для всех новых пользователей темой по умолчанию является Lumen.
    return AppSkin.vk;
  }
}

/// Стили фирменного логотипа, между которыми может переключаться пользователь.
///
/// Каждый стиль — это готовый квадратный ассет (full-bleed), который виджет
/// [ZLogo] вписывает в скруглённую плитку. Выбор хранится в настройках и
/// управляет логотипом по всему приложению.
enum ZLogoStyle {
  classic(
    'Classic',
    'assets/images/logo_classic.png',
    'Фирменный стеклянный знак на ярко-синем градиенте',
  ),
  papercraft(
    'Papercraft',
    'assets/images/logo_papercraft.png',
    'Объёмная бумажная аппликация с мягкими тенями',
  ),
  darkMode(
    'Dark Mode',
    'assets/images/logo_dark_mode.png',
    'Светящееся голубое стекло на глубоком тёмном фоне',
  ),
  premiumGold(
    'Premium Gold',
    'assets/images/logo_premium_gold.png',
    'Шлифованное золото на чёрном с металлической рамкой',
  ),
  neon(
    'Neon',
    'assets/images/logo_neon.png',
    'Яркие неоновые контуры на фиолетово-розовом градиенте',
  ),
  stealth(
    'Stealth',
    'assets/images/logo_stealth.png',
    'Тёмный хром и карбоновая текстура в строгом стиле',
  ),
  sunset(
    'Sunset',
    'assets/images/logo_sunset.png',
    'Тёплый закатный градиент с полупрозрачными рамками',
  ),
  aquaEmerald(
    'Aqua Emerald',
    'assets/images/logo_aqua_emerald.png',
    'Свежий бирюзово-изумрудный градиент со стеклянным эффектом',
  ),
  vintage(
    'Vintage',
    'assets/images/logo_vintage.png',
    'Ретро-открытка с потёртой бумагой и винтажной камерой',
  );

  const ZLogoStyle(this.label, this.asset, this.description);

  /// Короткое название стиля для интерфейса.
  final String label;

  /// Путь к квадратному изображению логотипа (full-bleed).
  final String asset;

  /// Пояснение в одну строку для экрана выбора.
  final String description;

  /// Короткий ключ стиля (`classic`, `dark_mode`, …). Им нативные части
  /// Android/iOS переключают иконку приложения на рабочем столе.
  String get iconKey => asset
      .split('/')
      .last
      .replaceFirst('logo_', '')
      .replaceAll('.png', '');

  static ZLogoStyle fromName(String? value) {
    for (final s in ZLogoStyle.values) {
      if (s.name == value) return s;
    }
    return ZLogoStyle.classic;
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

  // ---- Текущий скин -------------------------------------------------------
  // По умолчанию — Lumen: для всех новых пользователей при первом входе
  // активной темой интерфейса становится именно Lumen, а не Zest.
  static AppSkin _skin = AppSkin.vk;

  static AppSkin get skin => _skin;

  static bool get isVk => _skin == AppSkin.vk;

  /// Задаётся корнем приложения перед сборкой дерева при смене скина.
  /// Палитра, геометрия и анимации ветвятся по этому значению.
  static set skin(AppSkin value) => _skin = value;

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

  // ---- Палитра скина VK («Контент в квадрате») ---------------------------
  // Токены VKUI нового редизайна: чистый нейтральный фон, белые/графитовые
  // карточки, тонкие разделители без обводок, фирменный синий #0077FF для CTA
  // и алый #FF3347 для лайков и реакций.
  // Светлая.
  static const _vkBgL = Color(0xFFF2F3F5);
  static const _vkSurfaceL = Color(0xFFFFFFFF);
  static const _vkSurface2L = Color(0xFFF0F2F5);
  static const _vkSurface3L = Color(0xFFE1E3E6);
  static const _vkInkL = Color(0xFF0A0A0B);
  static const _vkInk2L = Color(0xFF6D7885);
  static const _vkInk3L = Color(0xFF99A2AD);
  static const _vkLineL = Color(0xFFDCE1E6);
  static const _vkLine2L = Color(0xFFEBEDF0);
  static const _vkPrimary2L = Color(0xFF0062CC);
  static const _vkPrimaryL = Color(0xFF0077FF);
  static const _vkOnPrimaryL = Color(0xFFFFFFFF);
  static const _vkPrimarySoftL = Color(0xFFE8F2FF);
  static const _vkOnPrimarySoftL = Color(0xFF0077FF);
  static const _vkSecondaryL = Color(0xFFFF3347);
  static const _vkOnSecondaryL = Color(0xFFFFFFFF);
  static const _vkSecondarySoftL = Color(0xFFFFE8EA);
  static const _vkOnSecondarySoftL = Color(0xFFFF3347);
  static const _vkTertiaryL = Color(0xFF4BB34B);
  static const _vkOnTertiaryL = Color(0xFFFFFFFF);
  static const _vkTertiarySoftL = Color(0xFFE1F3E1);
  static const _vkOnTertiarySoftL = Color(0xFF2F7D32);
  static const _vkDangerL = Color(0xFFE64646);
  static const _vkInverseL = Color(0xFF1E1F22);
  static const _vkArtInkL = Color(0xFF818C99);
  static const _vkOutlineL = Color(0xFFE1E3E6);
  static const _vkOnInverseL = Color(0xFFFFFFFF);

  // Тёмная — глубокий VK Dark (#0A0A0A / #19191A).
  static const _vkBgD = Color(0xFF0A0A0A);
  static const _vkSurfaceD = Color(0xFF19191A);
  static const _vkSurface2D = Color(0xFF232325);
  static const _vkSurface3D = Color(0xFF2C2C2E);
  static const _vkInkD = Color(0xFFE1E3E6);
  static const _vkInk2D = Color(0xFF8E9399);
  static const _vkInk3D = Color(0xFF6B7076);
  static const _vkLineD = Color(0xFF2C2D30);
  static const _vkLine2D = Color(0xFF232426);
  static const _vkPrimary2D = Color(0xFF1F6FD0);
  static const _vkPrimaryD = Color(0xFF2688EB);
  static const _vkOnPrimaryD = Color(0xFFFFFFFF);
  static const _vkPrimarySoftD = Color(0xFF17273B);
  static const _vkOnPrimarySoftD = Color(0xFF6EB0FF);
  static const _vkSecondaryD = Color(0xFFFF4557);
  static const _vkOnSecondaryD = Color(0xFFFFFFFF);
  static const _vkSecondarySoftD = Color(0xFF3A1A1E);
  static const _vkOnSecondarySoftD = Color(0xFFFF5C6C);
  static const _vkTertiaryD = Color(0xFF5FCE5F);
  static const _vkOnTertiaryD = Color(0xFF0A2A0A);
  static const _vkTertiarySoftD = Color(0xFF1B3320);
  static const _vkOnTertiarySoftD = Color(0xFF9FE0A0);
  static const _vkDangerD = Color(0xFFFF5C5C);
  static const _vkInverseD = Color(0xFFE9EAEC);
  static const _vkArtInkD = Color(0xFF909499);
  static const _vkOutlineD = Color(0xFF2C2D30);
  static const _vkOnInverseD = Color(0xFF0A0A0A);

  /// Выбирает значение токена по текущему скину и переданной яркости.
  /// Используется и геттерами (с текущей яркостью), и построением [ThemeData]
  /// (с явной яркостью), поэтому смена скина меняет и палитру, и тему сразу.
  static Color _skinPick(
    Brightness b,
    Color zestLight,
    Color zestDark,
    Color vkLight,
    Color vkDark,
  ) {
    if (_skin == AppSkin.vk) {
      return b == Brightness.dark ? vkDark : vkLight;
    }
    return b == Brightness.dark ? zestDark : zestLight;
  }

  static Color get bg => _skinPick(_brightness, _bgL, _bgD, _vkBgL, _vkBgD);
  static Color get surface =>
      _skinPick(_brightness, _surfaceL, _surfaceD, _vkSurfaceL, _vkSurfaceD);
  static Color get surface2 =>
      _skinPick(_brightness, _surface2L, _surface2D, _vkSurface2L, _vkSurface2D);
  static Color get surface3 =>
      _skinPick(_brightness, _surface3L, _surface3D, _vkSurface3L, _vkSurface3D);
  static Color get ink => _skinPick(_brightness, _inkL, _inkD, _vkInkL, _vkInkD);
  static Color get ink2 =>
      _skinPick(_brightness, _ink2L, _ink2D, _vkInk2L, _vkInk2D);
  static Color get ink3 =>
      _skinPick(_brightness, _ink3L, _ink3D, _vkInk3L, _vkInk3D);
  static Color get line =>
      _skinPick(_brightness, _lineL, _lineD, _vkLineL, _vkLineD);
  static Color get line2 =>
      _skinPick(_brightness, _line2L, _line2D, _vkLine2L, _vkLine2D);
  static Color get primary2 =>
      _skinPick(_brightness, _primary2L, _primary2D, _vkPrimary2L, _vkPrimary2D);
  static Color get primary =>
      _skinPick(_brightness, _primaryL, _primaryD, _vkPrimaryL, _vkPrimaryD);
  static Color get onPrimary =>
      _skinPick(_brightness, _onPrimaryL, _onPrimaryD, _vkOnPrimaryL, _vkOnPrimaryD);
  static Color get primarySoft =>
      _skinPick(_brightness, _primarySoftL, _primarySoftD, _vkPrimarySoftL, _vkPrimarySoftD);
  static Color get onPrimarySoft =>
      _skinPick(_brightness, _onPrimarySoftL, _onPrimarySoftD, _vkOnPrimarySoftL, _vkOnPrimarySoftD);
  static Color get secondary =>
      _skinPick(_brightness, _secondaryL, _secondaryD, _vkSecondaryL, _vkSecondaryD);
  static Color get onSecondary =>
      _skinPick(_brightness, _onSecondaryL, _onSecondaryD, _vkOnSecondaryL, _vkOnSecondaryD);
  static Color get secondarySoft =>
      _skinPick(_brightness, _secondarySoftL, _secondarySoftD, _vkSecondarySoftL, _vkSecondarySoftD);
  static Color get onSecondarySoft =>
      _skinPick(_brightness, _onSecondarySoftL, _onSecondarySoftD, _vkOnSecondarySoftL, _vkOnSecondarySoftD);
  static Color get tertiary =>
      _skinPick(_brightness, _tertiaryL, _tertiaryD, _vkTertiaryL, _vkTertiaryD);
  static Color get onTertiary =>
      _skinPick(_brightness, _onTertiaryL, _onTertiaryD, _vkOnTertiaryL, _vkOnTertiaryD);
  static Color get tertiarySoft =>
      _skinPick(_brightness, _tertiarySoftL, _tertiarySoftD, _vkTertiarySoftL, _vkTertiarySoftD);
  static Color get onTertiarySoft =>
      _skinPick(_brightness, _onTertiarySoftL, _onTertiarySoftD, _vkOnTertiarySoftL, _vkOnTertiarySoftD);
  static Color get danger =>
      _skinPick(_brightness, _dangerL, _dangerD, _vkDangerL, _vkDangerD);
  static Color get inverse =>
      _skinPick(_brightness, _inverseL, _inverseD, _vkInverseL, _vkInverseD);
  static Color get artInk =>
      _skinPick(_brightness, _artInkL, _artInkD, _vkArtInkL, _vkArtInkD);
  static Color get outline =>
      _skinPick(_brightness, _outlineL, _outlineD, _vkOutlineL, _vkOutlineD);
  static Color get onInverse =>
      _skinPick(_brightness, _onInverseL, _onInverseD, _vkOnInverseL, _vkOnInverseD);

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
  ///
  /// В скине VK заголовки набираются гротеском Plus Jakarta Sans — ближе к
  /// нейтральной типографике нового дизайна VK, без «чункового» характера.
  static TextStyle display(double size, {Color? color}) {
    if (skin == AppSkin.vk) {
      return GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.02,
        height: 1.12,
        color: color ?? ink,
      );
    }
    return GoogleFonts.bricolageGrotesque(
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: -size * 0.035,
      height: 1.05,
      color: color ?? ink,
    );
  }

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

  // ---- Движение (анимации) и тактильный отклик ----------------------------
  /// Базовая длительность переходов интерфейса.
  static Duration get motionBase => skin == AppSkin.vk
      ? const Duration(milliseconds: 240)
      : const Duration(milliseconds: 340);

  /// Быстрая длительность: нажатия и микро-отклики.
  static Duration get motionFast => skin == AppSkin.vk
      ? const Duration(milliseconds: 130)
      : const Duration(milliseconds: 110);

  /// Основная кривая движения. VK — стремительный easeOut, Zest — мягкий.
  static Curve get motionCurve => skin == AppSkin.vk
      ? const Cubic(0.22, 1.0, 0.36, 1.0)
      : Curves.easeInOutCubic;

  /// Кривая появления «с отскоком» (таб-бар, реакции, листы). VK — упругая.
  static Curve get motionSpring => skin == AppSkin.vk
      ? const Cubic(0.34, 1.48, 0.64, 1.0)
      : Curves.easeOutCubic;

  /// Тактильный отклик для микровзаимодействий нового дизайна VK.
  static void hapticTap() {
    if (isVk) HapticFeedback.selectionClick();
  }

  static void hapticImpact() {
    if (isVk) HapticFeedback.lightImpact();
  }

  static void hapticMedium() {
    if (isVk) HapticFeedback.mediumImpact();
  }

  // ---- Стекло и фон скина VK ----------------------------------------------
  static const _vkGlassL = Color(0xD4FFFFFF);
  static const _vkGlassD = Color(0xCC19191A);

  /// Полупрозрачная заливка панелей и наложений скина VK.
  static Color get glass => skin == AppSkin.vk
      ? (isDark ? _vkGlassD : _vkGlassL)
      : surface;

  /// Тонкая граница стекла/карточек в скине VK.
  static Color get glassBorder => skin == AppSkin.vk
      ? (isDark ? const Color(0x16FFFFFF) : const Color(0x12000000))
      : outline;

  /// Ненавязчивая граница обычных карточек в VK.
  static Color get cardBorder => skin == AppSkin.vk
      ? (isDark ? const Color(0x14FFFFFF) : const Color(0x0A000000))
      : outline;

  /// Мягкая тень поверхностей.
  static Color get glassShadow => skin == AppSkin.vk
      ? (isDark ? const Color(0x4D000000) : const Color(0x0D000000))
      : outline;

  /// Сила размытия фона под «хромом» (док, шапка, листы). 0 — без размытия.
  static double get glassBlur => skin == AppSkin.vk ? 20 : 0;

  /// Палитра фона страницы (в VK — чистый нейтральный фон без синевы,
  /// чтобы контент и медиа оставались на первом плане).
  static List<Color> get ambient => skin == AppSkin.vk
      ? (isDark
          ? const [Color(0xFF0A0A0A), Color(0xFF101012), Color(0xFF0A0A0A)]
          : const [Color(0xFFF2F3F5), Color(0xFFF4F5F7), Color(0xFFEBEDF0)])
      : [bg, bg, bg];

  /// Градиент фона под всем приложением (в Zest вырождается в сплошной фон).
  static LinearGradient get ambientGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: ambient,
  );

  /// Фон Scaffold. В скине VK прозрачный, чтобы просвечивал общий фон.
  static Color get canvas => skin == AppSkin.vk ? Colors.transparent : bg;

  /// Непрозрачный фон страницы: тот же градиент, что и у корня приложения.
  ///
  /// Нужен там, где на экране одновременно оказываются два экрана — скольжение
  /// между вкладками и переходы между страницами. Экраны скина VK прозрачны
  /// (см. [canvas]), поэтому без собственного фона они просвечивали бы друг
  /// сквозь друга и корневой градиент — при каждом переходе появлялась бы серая
  /// «пелена». Обёртка делает каждую страницу плотной, а поскольку градиент
  /// совпадает с корневым, в статике вид не меняется.
  static Widget backdrop({required Widget child}) => DecoratedBox(
    decoration: BoxDecoration(gradient: ambientGradient),
    child: child,
  );

  // ---- Геометрия скина VK («Контент в квадрате») -------------------------
  /// Радиус кнопок, поиска и чипов.
  static double get radiusPill => skin == AppSkin.vk ? 12 : 999;

  /// Радиус карточек и панелей (значение по умолчанию у [ZBlock]).
  static double get radiusCard => skin == AppSkin.vk ? 18 : 28;

  /// Радиус полей ввода.
  static double get radiusField => skin == AppSkin.vk ? 12 : 20;

  /// Сквиркл-форма (непрерывная кривая скругления, как в новом VK).
  static ContinuousRectangleBorder squircleShape(
    double radius, {
    BorderSide side = BorderSide.none,
  }) =>
      ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(radius * 1.35),
        side: side,
      );

  /// Светлая тема приложения.
  static ThemeData lightTheme() => _theme(Brightness.light);

  /// Тёмная тема приложения.
  static ThemeData darkTheme() => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final bg = _skinPick(brightness, _bgL, _bgD, _vkBgL, _vkBgD);
    final surface =
        _skinPick(brightness, _surfaceL, _surfaceD, _vkSurfaceL, _vkSurfaceD);
    final surface2 =
        _skinPick(brightness, _surface2L, _surface2D, _vkSurface2L, _vkSurface2D);
    final primary =
        _skinPick(brightness, _primaryL, _primaryD, _vkPrimaryL, _vkPrimaryD);
    final onPrimary =
        _skinPick(brightness, _onPrimaryL, _onPrimaryD, _vkOnPrimaryL, _vkOnPrimaryD);
    final ink = _skinPick(brightness, _inkL, _inkD, _vkInkL, _vkInkD);
    final ink2 = _skinPick(brightness, _ink2L, _ink2D, _vkInk2L, _vkInk2D);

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
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _SkinAwarePageTransitionsBuilder(),
          TargetPlatform.iOS: _SkinAwarePageTransitionsBuilder(),
          TargetPlatform.linux: _SkinAwarePageTransitionsBuilder(),
          TargetPlatform.macOS: _SkinAwarePageTransitionsBuilder(),
          TargetPlatform.windows: _SkinAwarePageTransitionsBuilder(),
          TargetPlatform.fuchsia: _SkinAwarePageTransitionsBuilder(),
        },
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
  }
}

/// Skin-aware page transitions builder:
/// в VK — плавный нативный слайд с параллаксом и лёгким затемнением,
/// в Zest — мягкое проявление с небольшим сдвигом.
class _SkinAwarePageTransitionsBuilder extends PageTransitionsBuilder {
  const _SkinAwarePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final isVk = Z.skin == AppSkin.vk;
    if (isVk) {
      final curve = const Cubic(0.22, 1.0, 0.36, 1.0);
      final incoming = CurvedAnimation(parent: animation, curve: curve);
      final outgoing = CurvedAnimation(parent: secondaryAnimation, curve: curve);
      final slideIn = Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(incoming);
      final slideOut = Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.28, 0.0),
      ).animate(outgoing);

      return SlideTransition(
        position: slideOut,
        child: SlideTransition(
          position: slideIn,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 24,
                  offset: Offset(-6, 0),
                ),
              ],
            ),
            // Входящая страница плотная (см. [Z.backdrop]): иначе во время
            // слайда сквозь неё просвечивал бы предыдущий экран и корневой фон.
            child: Z.backdrop(child: child),
          ),
        ),
      );
    }

    // Zest: без проявления «из прозрачности». Экраны непрозрачные, и пока
    // входящий экран прозрачен, сквозь него просвечивает предыдущий — при
    // каждом переходе получается серо-мутная пелена. Держим оба экрана
    // плотными: входящий мягко подъезжает, уходящий чуть уходит в сторону.
    const curve = Curves.easeInOutCubic;
    final incoming = animation.drive(CurveTween(curve: curve));
    final outgoing = secondaryAnimation.drive(CurveTween(curve: curve));
    final slideIn = Tween<Offset>(
      begin: const Offset(0.08, 0),
      end: Offset.zero,
    ).animate(incoming);
    final slideOut = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.02, 0),
    ).animate(outgoing);

    return SlideTransition(
      position: slideOut,
      child: SlideTransition(
        position: slideIn,
        // Плотная подложка: экраны непрозрачные (см. [Z.canvas]),
        // иначе во время перехода просвечивал бы предыдущий экран.
        child: Z.backdrop(child: child),
      ),
    );
  }
}
