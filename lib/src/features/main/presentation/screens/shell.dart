import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();
    // value: 1 — первый кадр сразу показывает контент без вступительной анимации.
    _tabTransition = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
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
      return false;
    }
    if (notification is! ScrollUpdateNotification) return false;

    final metrics = notification.metrics;
    final pixels = metrics.pixels;
    final last = _lastScrollPixels ?? pixels;
    _lastScrollPixels = pixels;

    // Дошли до конца — док обязан быть виден.
    final atBottom =
        metrics.maxScrollExtent > 0 &&
        pixels >= metrics.maxScrollExtent - 12;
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
    // смене режима темы явно перестраиваем вкладки — иначе уже открытые экраны
    // остались бы в старых цветах.
    context.select<SettingsBloc, AppThemeMode>(
      (bloc) => bloc.state.data.themeMode,
    );

    // Высота, которую занимает плавающий док снизу: системный safe-area +
    // нижний отступ + сам док + небольшой зазор. Контент таб-экранов
    // резервирует её, чтобы последний элемент не прятался за доком.
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final dockInset = safeBottom + 10 + 20 + 12;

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

    // Мягкое появление содержимого вкладки: короткий кросс-фейд с лёгким
    // подъёмом снизу. Состояние и позиции скролла всех вкладок при этом
    // сохраняются (IndexedStack не пересобирается) — анимируется лишь слой
    // поверх, поэтому переключение не «дёргается» и не теряет контекст.
    final animatedContent = AnimatedBuilder(
      animation: _tabTransition,
      child: content,
      builder: (context, child) {
        final double t = Curves.easeOutCubic.transform(_tabTransition.value);
        return Opacity(
          opacity: _tabMinOpacity + (1 - _tabMinOpacity) * t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * _tabSlide),
            child: child,
          ),
        );
      },
    );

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
      backgroundColor: Z.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          animatedContent,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ZDock(
                      index: _index,
                      onChanged: _onTabChanged,
                      onCompose: _openComposer,
                      onReselect: _refreshTab,
                    ),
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
