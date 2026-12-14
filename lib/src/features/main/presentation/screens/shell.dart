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

  /// Прогресс появления содержимого активной вкладки. При каждом переключении
  /// проигрывается заново (0 → 1): новый экран появляется мягко — с лёгким
  /// подъёмом и проявлением, вместо мгновенной «жёсткой» смены, как в TikTok.
  late final AnimationController _tabTransition;

  /// Минимальная непрозрачность в начале перехода — контент не «мигает» с
  /// нуля, а лишь слегка проявляется из почти прозрачного состояния.
  static const double _tabMinOpacity = 0.5;

  /// Насколько содержимое приподнимается в начале перехода (в логических px).
  static const double _tabSlide = 12;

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
      duration: Z.motionBase,
      value: 1,
    );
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
    setState(() => _index = index);
    // Запускаем мягкое появление содержимого новой вкладки.
    _tabTransition.forward(from: 0);
    // На новой вкладке док показываем и сбрасываем отслеживание скролла.
    _lastScrollPixels = null;
    _setNavVisible(true);
    // У новой вкладки свой контент под доком — пересчитываем контраст.
    _maybeProbeDock(force: true);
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
      _tabTransition.duration = Z.motionBase;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _tabTransition.forward(from: 0);
        _maybeProbeDock(force: true);
      });
    }

    // Высота, которую занимает док снизу. В VK панель полноширинная и прижата
    // к самому низу — контент уходит под неё и размывается; в Zest док —
    // плавающая капсула с внешними отступами и выступающей кнопкой «+».
    final bool vk = Z.skin == AppSkin.vk;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final dockInset = vk
        ? safeBottom + ZDock.vkBarHeight + 8
        : safeBottom + 10 + ZDock.occupiedHeight + 12;

    final content = ZDockInset(
      bottom: dockInset,
      child: IndexedStack(
        index: _index,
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

    // Мягкое появление содержимого вкладки: короткий кросс-фейд с лёгким
    // подъёмом снизу. Состояние и позиции скролла всех вкладок при этом
    // сохраняются (IndexedStack не пересобирается) — анимируется лишь слой
    // поверх, поэтому переключение не «дёргается» и не теряет контекст.
    final animatedContent = AnimatedBuilder(
      animation: _tabTransition,
      child: measuredContent,
      builder: (context, child) {
        final double t = Z.motionCurve.transform(_tabTransition.value);
        // Скин VK — стремительный пружинистый переход с минимальным сдвигом;
        // Zest — мягкое проявление с подъёмом снизу.
        final double scaleFrom = vk ? 0.965 : 0.985;
        final double minOpacity = vk ? 0.25 : _tabMinOpacity;
        final double slide = vk ? 8.0 : _tabSlide;
        return Opacity(
          opacity: minOpacity + (1 - minOpacity) * t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * slide),
            child: Transform.scale(
              scale: scaleFrom + (1 - scaleFrom) * t,
              child: child,
            ),
          ),
        );
      },
    );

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
                  )
                // Zest: плавающая капсула с внешними отступами.
                : Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 10 + safeBottom),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: ZDock(
                          index: _index,
                          onChanged: _onTabChanged,
                          onCompose: _openComposer,
                          onReselect: _refreshTab,
                          visible: _navVisible,
                          onDarkBackground: _dockOnDark,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
