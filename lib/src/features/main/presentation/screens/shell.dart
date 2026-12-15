import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/utils/profile_widget_sync.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';

import '../../../../../widgets/glass_dock.dart';
import '../../../../../widgets/zest_widgets.dart';
import '../../../chat/presentation/screens/chat_screen.dart';
import '../../../explore/presentation/screens/explore_screen.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../share_moment/presentation/screens/share_moment_screen.dart';

/// Hosts the four dock tabs. Notifications, Moment View and Share Moment
/// are pushed on top of it. Публикация момента открывается центральной
/// кнопкой «+» прямо в доке.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with SingleTickerProviderStateMixin {
  int _index = 0;

  /// Порядок вкладок в ряду навбара слева-направо (без кнопки «+», у которой
  /// нет своего экрана): Feed, Explore, Chat, Profile — логические индексы
  /// 0, 1, 3, 2. Скольжение считаем по этим позициям, а не по логическим
  /// индексам: иначе переход Feed → Chat проезжал бы через Profile.
  static const List<int> _navOrder = [0, 1, 3, 2];

  /// Позиция вкладки в ряду навбара (0..3).
  static int _slotOf(int index) => _navOrder.indexOf(index);

  /// Кривая перехода: разгон-торможение, движение начинается и кончается мягко.
  static double _tabEase(double t) => Curves.easeInOutCubic.transform(t);

  /// Длительность скользящего перехода между вкладками. Чуть длиннее базовой
  /// анимации: так полнокадровое скольжение читается мягче и не «проскакивает».
  static const Duration _tabTransitionDuration = Duration(milliseconds: 380);

  /// Прогресс скользящего перехода (0 → 1): позиция едет от [_fromSlot] к
  /// [_toSlot].
  late final AnimationController _tabTransition;

  /// Начальная и конечная ПОЗИЦИИ в ряду навбара для текущего перехода.
  ///
  /// Хранится не «предыдущий индекс», а именно непрерывная позиция: если
  /// пользователь тапнет по третьей вкладке, пока не доехал переход на вторую,
  /// анимация стартует ровно с текущего места, а не прыгает назад и не проезжает
  /// лишние разделы.
  double _fromSlot = 0;
  double _toSlot = 0;

  /// Текущая (анимированная) позиция в ряду навбара.
  double get _currentSlot =>
      _fromSlot + (_toSlot - _fromSlot) * _tabEase(_tabTransition.value);

  /// Сигнал для ленты: увеличивается при повторном тапе по вкладке «Feed»,
  /// чтобы лента обновилась, как в TikTok.
  final ValueNotifier<int> _feedRefresh = ValueNotifier<int>(0);

  /// Сигнал для «Explore»: увеличивается только при повторном тапе по вкладке,
  /// чтобы список моментов перемешался заново. При обычном входе на вкладку
  /// выдача не трогается — она загружается один раз.
  final ValueNotifier<int> _exploreRefresh = ValueNotifier<int>(0);

  /// Сигнал для «Profile»: повторный тап по вкладке — перезагрузить профиль и
  /// поднять страницу на самый верх.
  final ValueNotifier<int> _profileRefresh = ValueNotifier<int>(0);

  /// Сигнал для «Chat»: повторный тап по вкладке — перечитать диалоги и
  /// поднять список на самый верх.
  final ValueNotifier<int> _chatRefresh = ValueNotifier<int>(0);

  /// Потоковая синхронизация профиля с home-screen виджетами.
  ProfileWidgetSync? _widgetSync;

  /// Показывать ли нижний док. Прячется при скролле вниз и возвращается
  /// при скролле вверх или у достижения конца списка.
  bool _navVisible = true;

  /// Последняя позиция скролла активного списка (для определения направления).
  double? _lastScrollPixels;

  /// Обёртка контента, по которой берём «пробу» пикселей под доком.
  final GlobalKey _dockProbeKey = GlobalKey();

  /// Тёмный ли фон под доком. Управляет авто-контрастом иконок VK-панели:
  /// на тёмном фоне они становятся белыми, на светлом — тёмными.
  bool _dockOnDark = false;

  /// Защита от параллельных проб: захват кадра — асинхронный.
  bool _probing = false;

  /// Момент последней пробы — чтобы не захватывать кадр каждый тик скролла.
  DateTime _lastProbeAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Как часто можно пересчитывать контраст: 4–5 проб в секунду незаметны
  /// на глаз, но успевают за прокруткой контента под доком.
  static const Duration _probeInterval = Duration(milliseconds: 220);

  /// Предыдущий скин: при переключении Zest <-> VK запускаем плавное
  /// обновление контента и сбрасываем пробу контраста.
  late AppSkin _lastSkin;

  @override
  void initState() {
    super.initState();
    _lastSkin = Z.skin;
    // value: 1 — первый кадр сразу показывает контент без вступительной анимации.
    _tabTransition = AnimationController(
      vsync: this,
      duration: _tabTransitionDuration,
      value: 1,
    );
    _fromSlot = _toSlot = _slotOf(_index).toDouble();
    // Контраст иконок пересчитываем только когда переход закончился: во время
    // скольжения под доком проезжают два экрана и замер дал бы «мигание».
    _tabTransition.addStatusListener(_onTabTransitionStatus);
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _widgetSync = ProfileWidgetSync(
        profileBloc: context.read<ProfileBloc>(),
        momentRepository: context.read<MomentRepository>(),
      )..start(user);
    }
  }

  @override
  void dispose() {
    _widgetSync?.stop();
    _tabTransition.dispose();
    _feedRefresh.dispose();
    _exploreRefresh.dispose();
    _profileRefresh.dispose();
    _chatRefresh.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    // Повторный тап по уже активной вкладке — не переключаемся, а обновляем
    // её содержимое и уводим список в начало, как «перезагрузка» страницы.
    if (index == _index) {
      _refreshTab(index);
      return;
    }
    // Стартуем переход с текущей позиции, а не с нуля: при быстрых тапах
    // подряд переход не «прыгает» и не проезжает лишние разделы.
    final double from = _currentSlot;
    setState(() {
      _index = index;
      _fromSlot = from;
      _toSlot = _slotOf(index).toDouble();
    });
    _tabTransition.forward(from: 0);
    // На новой вкладке док показываем и сбрасываем отслеживание скролла.
    _lastScrollPixels = null;
    _setNavVisible(true);
  }

  /// По завершении скольжения уточняем контраст иконок под новым контентом.
  void _onTabTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _maybeProbeDock(force: true);
  }

  /// Обновляет содержимое вкладки [index]: лента и «Explore» перемешивают
  /// выдачу заново, профиль и настройки перечитывают свои данные. Каждый экран
  /// по этому сигналу сам поднимает список на самый верх.
  void _refreshTab(int index) {
    switch (index) {
      case 0:
        _feedRefresh.value++;
      case 1:
        _exploreRefresh.value++;
      case 2:
        _profileRefresh.value++;
      case 3:
        _chatRefresh.value++;
    }
  }

  void _setNavVisible(bool value) {
    if (_navVisible == value) return;
    setState(() => _navVisible = value);
  }

  /// Запускает пробу фона под доком не чаще [_probeInterval] (или принудительно).
  void _maybeProbeDock({bool force = false}) {
    // Контраст нужен только полупрозрачной панели VK: Zest-док непрозрачный и
    // подстраивается под тему сам, а glass-доку адаптивность даёт сам пакет.
    if (Z.skin != AppSkin.vk) return;
    // Во время скольжения под доком проезжают два экрана: замер дал бы
    // случайную яркость, и иконки дока «мигали» бы. Ждём конца перехода.
    if (_tabTransition.isAnimating) return;
    final DateTime now = DateTime.now();
    if (!force && now.difference(_lastProbeAt) < _probeInterval) return;
    _lastProbeAt = now;
    unawaited(_probeDockBackdrop());
  }

  /// Снимает нижнюю полосу контента, лежащую под доком, и по её средней
  /// яркости решает, тёмный там фон или светлый.
  Future<void> _probeDockBackdrop() async {
    if (_probing) return;
    final BuildContext? probeContext = _dockProbeKey.currentContext;
    if (probeContext == null) return;
    final RenderObject? boundary = probeContext.findRenderObject();
    if (boundary is! RenderRepaintBoundary || boundary.debugNeedsPaint) return;

    _probing = true;
    try {
      // Низкий pixelRatio: нам нужна лишь средняя яркость, а не детали,
      // поэтому захват кадра остаётся дешёвым даже на длинных списках.
      final ui.Image image = await boundary.toImage(pixelRatio: 0.06);
      final int width = image.width;
      final int height = image.height;
      final ByteData? bytes =
          await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (bytes == null || width <= 0 || height <= 0) return;

      // Усредняем нижнюю четверть кадра — это и есть область под доком.
      final int startRow = (height * 0.75).floor().clamp(0, height - 1);
      double sumR = 0;
      double sumG = 0;
      double sumB = 0;
      int count = 0;
      for (int y = startRow; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final int i = (y * width + x) * 4;
          sumR += bytes.getUint8(i);
          sumG += bytes.getUint8(i + 1);
          sumB += bytes.getUint8(i + 2);
          count++;
        }
      }
      if (count == 0) return;
      final double r = sumR / count / 255.0;
      final double g = sumG / count / 255.0;
      final double b = sumB / count / 255.0;

      // Иконки читаются сквозь полупрозрачную заливку панели ([Z.glass]) —
      // фон словно разбавлен ею. Учитываем это, иначе тёмный контент под
      // светлым стеклом ошибочно дал бы «тёмный фон».
      final double a = Z.glass.a;
      final double effectiveR = r * (1 - a) + Z.glass.r * a;
      final double effectiveG = g * (1 - a) + Z.glass.g * a;
      final double effectiveB = b * (1 - a) + Z.glass.b * a;
      final double luminance =
          0.2126 * effectiveR + 0.7152 * effectiveG + 0.0722 * effectiveB;

      final bool onDark = luminance < 0.5;
      if (mounted && onDark != _dockOnDark) {
        setState(() => _dockOnDark = onDark);
      }
    } catch (_) {
      // Захват кадра может сорваться (кадр ещё рисуется) — просто пропускаем,
      // следующая проба уточнит значение.
    } finally {
      _probing = false;
    }
  }

  /// Прячет док при скролле вниз, показывает при скролле вверх или когда
  /// пользователь долистал до конца. Уведомления прилетают от того списка
  /// вкладки, который сейчас прокручивается.
  bool _handleScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollStartNotification) {
      _lastScrollPixels = notification.metrics.pixels;
      return false;
    }
    // Скролл остановился (палец отпущен и инерция закончилась) — возвращаем
    // док к обычному размеру, как просил пользователь.
    if (notification is ScrollEndNotification) {
      _lastScrollPixels = null;
      _setNavVisible(true);
      // Скролл остановился — уточняем контраст иконок под новым контентом.
      _maybeProbeDock(force: true);
      return false;
    }
    if (notification is! ScrollUpdateNotification) return false;

    final metrics = notification.metrics;
    final pixels = metrics.pixels;
    final last = _lastScrollPixels ?? pixels;
    _lastScrollPixels = pixels;

    // Дошли до конца — док обязан быть виден.
    final atBottom =
        metrics.maxScrollExtent > 0 && pixels >= metrics.maxScrollExtent - 12;
    if (atBottom) {
      _setNavVisible(true);
      return false;
    }

    final delta = pixels - last;
    if (delta > 2) {
      _setNavVisible(false); // скролл вниз — прячем
    } else if (delta < -2) {
      _setNavVisible(true); // скролл вверх — показываем
    }
    // Контент под доком меняется во время прокрутки — обновляем контраст.
    _maybeProbeDock();
    return false;
  }

  void _openComposer() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ShareMomentScreen()));
  }

  @override
  Widget build(BuildContext context) {
    // Стиль дока берётся из настроек (Settings → Navigation Style).
    final glassDock = context.select<SettingsBloc, bool>(
      (bloc) => bloc.state.data.glassDock,
    );

    // Режим подписей нижней навигации (Settings → Bottom Navigation):
    // «иконка + текст» или только иконки.
    final showLabels =
        context.select<SettingsBloc, NavLabelMode>(
          (bloc) => bloc.state.data.navLabelMode,
        ) ==
        NavLabelMode.labelAndIcon;

    // Палитра Z глобальная и не приходит через InheritedWidget, поэтому при
    // смене режима темы или скина явно перестраиваем вкладки — иначе уже
    // открытые экраны остались бы в старых цветах.
    context.select<SettingsBloc, AppThemeMode>(
      (bloc) => bloc.state.data.themeMode,
    );
    final currentSkin = context.select<SettingsBloc, AppSkin>(
      (bloc) => bloc.state.data.appDesign,
    );
    if (currentSkin != _lastSkin) {
      _lastSkin = currentSkin;
      _tabTransition.duration = _tabTransitionDuration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        // Перестраиваем вкладки на месте, без проезда между разделами.
        _fromSlot = _toSlot = _slotOf(_index).toDouble();
        _tabTransition.forward(from: 0);
      });
    }

    // Высота, которую занимает док снизу. В VK панель полноширинная и прижата
    // к самому низу — контент уходит под неё и размывается; в Zest док —
    // плавающая капсула с внешними отступами и выступающей кнопкой «+».
    final bool vk = Z.skin == AppSkin.vk;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // Оба дока (Lumen и Zest) теперь полноширинные и закреплены у нижнего
    // края. Отступ под ними = высота панели + системная зона снизу.
    final barHeight = vk
        ? (showLabels ? ZDock.vkBarHeight : ZDock.vkIconOnlyBarHeight)
        : (showLabels ? ZDock.occupiedHeight : ZDock.iconOnlyOccupiedHeight);
    final dockInset = safeBottom + barHeight;

    final content = ZDockInset(
      bottom: dockInset,
      child: _SlidingTabs(
        index: _index,
        fromSlot: _fromSlot,
        toSlot: _toSlot,
        progress: _tabTransition,
        children: [
          FeedScreen(refreshSignal: _feedRefresh),
          ExploreScreen(refreshSignal: _exploreRefresh),
          ProfileScreen(refreshSignal: _profileRefresh),
          ChatScreen(refreshSignal: _chatRefresh),
        ],
      ),
    );

    // Границу для пробы пикселей под доком ставим только там, где она нужна:
    // полупрозрачной VK-панели. В glass-режиме адаптивность даёт сам пакет,
    // а лишняя граница может помешать его преломлению фона.
    final Widget measuredContent = (vk && !glassDock)
        ? RepaintBoundary(key: _dockProbeKey, child: content)
        : content;

    // Скользящий переход между вкладками реализован внутри [_SlidingTabs],
    // который слушает [_tabTransition] и смещает все экраны по горизонтали.
    // Здесь оставляем обёртку, чтобы не трогать места использования ниже.
    final animatedContent = measuredContent;

    // После кадра пересчитываем контраст иконок: фон под доком мог измениться
    // (первый показ, загрузка фото, смена вкладки/скина/темы). Троттлинг внутри
    // [_maybeProbeDock] не даёт захватывать кадр слишком часто.
    if (vk && !glassDock) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeProbeDock());
    }

    // Стеклянный вариант: пакету liquid_glass_easy нужен собственный шкафол,
    // поэтому ZGlassDock сам собирает тело + док.
    if (glassDock) {
      return ZGlassDock(
        body: NotificationListener<ScrollNotification>(
          onNotification: _handleScroll,
          child: animatedContent,
        ),
        index: _index,
        onChanged: _onTabChanged,
        onCompose: _openComposer,
        onReselect: _refreshTab,
        visible: _navVisible,
        showLabels: showLabels,
      );
    }

    return Scaffold(
      backgroundColor: Z.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          animatedContent,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: vk
                // VK: панель прижата к нижнему краю и растянута во всю ширину,
                // без внешних отступов — контент прокручивается прямо под ней.
                // Системную зону снизу панель учитывает сама, поэтому
                // SafeArea здесь не нужен.
                ? ZDock(
                    index: _index,
                    onChanged: _onTabChanged,
                    onCompose: _openComposer,
                    onReselect: _refreshTab,
                    visible: _navVisible,
                    onDarkBackground: _dockOnDark,
                    showLabels: showLabels,
                  )
                // Zest: полноширинная панель, закреплённая у нижнего края —
                // повторяет раскладку Lumen. Системную зону снизу панель
                // также учитывает сама.
                : ZDock(
                    index: _index,
                    onChanged: _onTabChanged,
                    onCompose: _openComposer,
                    onReselect: _refreshTab,
                    visible: _navVisible,
                    onDarkBackground: _dockOnDark,
                    showLabels: showLabels,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Контейнер вкладок с горизонтальным скользящим переходом.
///
/// В отличие от [IndexedStack], который мгновенно показывает только активный
/// экран, [_SlidingTabs] держит все экраны в дереве (сохраняя их состояние и
/// позиции скролла) и смещает их по горизонтали. Во время перехода между
/// вкладками промежуточные экраны проезжают через область просмотра,
/// создавая ощущение непрерывного потока между разделами.
///
/// Движение получается мягким за счёт двух приёмов:
///  * плавная кривая с разгоном и торможением — переход не «дёргает» глаз;
///  * отдельный слой ([RepaintBoundary]) на каждый экран, поэтому на кадре
///    меняется лишь положение готовой текстуры, а не её содержимое.
///
/// Экраны едут плотными (без прозрачности): они непрозрачные, и любое
/// подтухание сразу проявляло бы фон Scaffold серой пеленой.
///
/// [progress] — значение 0..1: на 0 позиция равна [fromSlot], на 1 — [toSlot].
class _SlidingTabs extends StatelessWidget {
  const _SlidingTabs({
    required this.index,
    required this.fromSlot,
    required this.toSlot,
    required this.progress,
    required this.children,
  });

  /// Логический индекс активной вкладки — только она принимает нажатия.
  final int index;

  /// Начальная и конечная позиции в ряду навбара для текущего перехода.
  final double fromSlot;
  final double toSlot;

  final Animation<double> progress;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        // Разгон-торможение: скольжение начинается и заканчивается мягко.
        final double t = _ShellState._tabEase(progress.value);
        // Текущая ПОЗИЦИЯ в ряду навбара. Каждый экран смещается на
        // (своя позиция − эта) ширины экрана, поэтому во время анимации видны
        // именно те соседние разделы, которые соседствуют в навбаре.
        final double slot = fromSlot + (toSlot - fromSlot) * t;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (int i = 0; i < children.length; i++)
                _buildTab(i, _ShellState._slotOf(i) - slot, children[i]),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTab(int i, double d, Widget child) {
    // d = 0 — экран по центру; |d| = 1 — соседний; больше 1 — дальше.
    final bool centered = d.abs() < 0.002;

    // Набор обёрток всегда один и тот же — меняются только ЗНАЧЕНИЯ их
    // параметров. Если добавлять или убирать обёртку по условию, дерево
    // элементов под ней меняется, и Flutter полностью пересоздаёт экран вместе
    // со всем содержимым: картинки загружаются заново, посты запрашиваются
    // повторно, позиция скролла теряется.
    //
    // Прозрачности у экранов нет намеренно: они непрозрачные, и если их
    // подтухлять (Opacity), сквозь них начинает просвечивать фон Scaffold —
    // при каждом переходе появляется серая «пелена». Экраны должны ехать
    // плотными, как две соседние страницы.
    return Positioned.fill(
      // Только активная вкладка принимает нажатия; остальные проезжают мимо и
      // не должны перехватывать жесты.
      child: IgnorePointer(
        ignoring: i != index,
        // Уехавшие вкладки не озвучиваются скринридером.
        child: ExcludeSemantics(
          excluding: !centered,
          child: FractionalTranslation(
            translation: Offset(d, 0),
            // Отдельный слой на экран: на кадре меняется только положение
            // готовой текстуры, содержимое не перерисовывается. Плотная
            // подложка [Z.backdrop] не даёт соседним экранам просвечивать друг
            // сквозь друга и корневой фон во время скольжения.
            child: RepaintBoundary(child: Z.backdrop(child: child)),
          ),
        ),
      ),
    );
  }
}
