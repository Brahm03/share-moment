import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/firebase_options.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/auth_service.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/core/service/push_notification_service.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/screens/splash_screen.dart';
import 'package:share_moment/src/features/auth/repository/auth_repository.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/notification/repository/notification_repository.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  final pushNotificationService = PushNotificationService();
  await pushNotificationService.init();
  runApp(MainApp(pushNotificationService: pushNotificationService));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, required this.pushNotificationService});

  final PushNotificationService pushNotificationService;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<PushNotificationService>.value(
          value: pushNotificationService,
        ),
        RepositoryProvider<DeviceSessionService>(
          create: (_) => DeviceSessionService(),
        ),
        RepositoryProvider<NotificationRepository>(
          create: (_) => NotificationRepository(),
        ),
        RepositoryProvider<UserFirestoreService>(
          create: (_) => UserFirestoreService(),
        ),
        RepositoryProvider<AuthRepository>(
          create: (_) => AuthRepositoryImpl(authService: AuthService()),
        ),
        RepositoryProvider<SettingsRepository>(
          create: (_) => SettingsRepositoryImpl(),
        ),
        RepositoryProvider<ProfileRepository>(
          create: (context) => ProfileRepositoryImpl(
            firestoreService: context.read<UserFirestoreService>(),
          ),
        ),
        RepositoryProvider<FollowRepository>(
          create: (context) => FollowRepositoryImpl(
            notificationRepository: context.read<NotificationRepository>(),
          ),
          dispose: (repo) => repo.dispose(),
        ),
        RepositoryProvider<MomentRepository>(
          create: (context) => MomentRepositoryImpl(
            notificationRepository: context.read<NotificationRepository>(),
          ),
        ),
        RepositoryProvider<DeezerService>(
          create: (_) => DeezerService(),
          dispose: (service) => service.dispose(),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (context) =>
                AuthBloc(authRepository: context.read<AuthRepository>())
                  ..add(const AuthStarted()),
          ),
          BlocProvider<SettingsBloc>(
            create: (context) => SettingsBloc(
              settingsRepository: context.read<SettingsRepository>(),
            )..add(const SettingsStarted()),
          ),
          BlocProvider<ProfileBloc>(
            create: (context) => ProfileBloc(
              profileRepository: context.read<ProfileRepository>(),
              momentRepository: context.read<MomentRepository>(),
            )..add(const ProfileStarted()),
          ),
        ],
        child: BlocListener<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is AuthAuthenticated) {
              pushNotificationService.bindUser(state.user.uid);
              unawaited(
                context.read<DeviceSessionService>().registerLoginSession(
                  state.user,
                ),
              );
              context.read<ProfileBloc>().add(
                ProfileStarted(uid: state.user.uid, user: state.user),
              );
              context.read<SettingsBloc>().add(
                SettingsStarted(user: state.user),
              );
            } else if (state is AuthUnauthenticated) {
              pushNotificationService.unbindUser();
              context.read<DeviceSessionService>().reset();
              context.read<ProfileBloc>().add(const ProfileCleared());
              context.read<SettingsBloc>().add(const SettingsCleared());
            }
          },
          child: const _AppRoot(),
        ),
      ),
    );
  }
}

/// Корень приложения: держит статическую палитру [Z] в синхроне с выбранным
/// режимом темы и отдаёт MaterialApp светлую/тёмную тему.
///
/// Палитра Z — глобальная, поэтому её яркость выставляется здесь до сборки
/// дерева. Смена режима (или системной яркости) пересобирает этот виджет, а
/// вместе с ним и вкладки [Shell], которые явно подписаны на режим темы.
class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> with WidgetsBindingObserver {
  Brightness _platform = Brightness.light;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _platform = WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    setState(() {
      _platform = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mode = context.select<SettingsBloc, AppThemeMode>(
      (bloc) => bloc.state.data.themeMode,
    );
    // Стиль логотипа, выбранный в настройках, раздаём вниз через scope, чтобы
    // ZLogo менялся по всему приложению из одного места.
    final logoStyle = context.select<SettingsBloc, ZLogoStyle>(
      (bloc) => bloc.state.data.logoStyle,
    );
    final resolved = switch (mode) {
      AppThemeMode.light => Brightness.light,
      AppThemeMode.dark => Brightness.dark,
      AppThemeMode.system => _platform,
    };
    // Синхронизируем глобальную палитру до сборки дерева ниже.
    Z.brightness = resolved;

    return ZLogoStyleScope(
      style: logoStyle,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: Z.lightTheme(),
        darkTheme: Z.darkTheme(),
        themeMode: switch (mode) {
          AppThemeMode.light => ThemeMode.light,
          AppThemeMode.dark => ThemeMode.dark,
          AppThemeMode.system => ThemeMode.system,
        },
        home: const SplashScreen(),
      ),
    );
  }
}
