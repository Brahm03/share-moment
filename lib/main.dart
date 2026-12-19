import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:share_moment/firebase_options.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/service/auth_service.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/core/service/push_notification_service.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/ad_service.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/screens/auth_gate.dart';
import 'package:share_moment/src/features/auth/repository/auth_repository.dart';
import 'package:share_moment/src/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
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
  // Прогреваем Google Mobile Ads SDK заранее, чтобы к моменту показа рекламы
  // в рилсах баннер успел инициализироваться. На неподдерживаемых платформах
  // вызов безопасно завершается без рекламы.
  unawaited(AdService.ensureInitialized());
  runApp(MainApp(pushNotificationService: pushNotificationService));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!kIsWeb) {
      unawaited(
        MobileAds.instance.initialize().then<void>((_) {}).catchError((
          Object error,
        ) {
          debugPrint('Mobile Ads initialization failed: $error');
        }),
      );
    }
    unawaited(
      pushNotificationService.init().catchError((Object error) {
        debugPrint('Push initialization failed: $error');
      }),
    );
  });
}

class MainApp extends StatefulWidget {
  const MainApp({super.key, required this.pushNotificationService});

  final PushNotificationService pushNotificationService;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _revokedSignOutPending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.pushNotificationService.onOpenChat = (conversation) {
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(conversation: conversation),
        ),
      );
    };
  }

  @override
  void didChangePlatformBrightness() {
    super.didChangePlatformBrightness();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.pushNotificationService.onOpenChat = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pushNotificationService = widget.pushNotificationService;

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<PushNotificationService>.value(
          value: pushNotificationService,
        ),
        RepositoryProvider<DeviceSessionService>(
          create: (_) => DeviceSessionService(),
          dispose: (service) => service.reset(),
        ),
        RepositoryProvider<NotificationRepository>(
          create: (_) => NotificationRepository(),
        ),
        RepositoryProvider<UserFirestoreService>(
          create: (_) => UserFirestoreService(),
        ),
        RepositoryProvider<AuthRepository>(
          create: (context) => AuthRepositoryImpl(
            authService: AuthService(
              deviceSessionService: context.read<DeviceSessionService>(),
            ),
          ),
        ),
        RepositoryProvider<SettingsRepository>(
          create: (_) => SettingsRepositoryImpl(),
        ),
        RepositoryProvider<ChatRepository>(create: (_) => ChatRepositoryImpl()),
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
        child: MultiBlocListener(
          listeners: [
            BlocListener<SettingsBloc, SettingsState>(
              listenWhen: (prev, curr) =>
                  prev.data.pushNotifications != curr.data.pushNotifications,
              listener: (_, state) {
                pushNotificationService.setEnabled(
                  state.data.pushNotifications,
                );
              },
            ),
            BlocListener<AuthBloc, AuthState>(
              listener: (context, state) {
                if (state is AuthAuthenticated) {
                  final authBloc = context.read<AuthBloc>();
                  pushNotificationService.bindUser(state.user.uid);
                  unawaited(
                    context
                        .read<DeviceSessionService>()
                        .registerAndMonitorSession(
                          state.user,
                          onRevoked: () {
                            _revokedSignOutPending = true;
                            if (!authBloc.isClosed) {
                              authBloc.add(const AuthSignOutRequested());
                            }
                          },
                        ),
                  );
                  context.read<ProfileBloc>().add(
                    ProfileStarted(uid: state.user.uid, user: state.user),
                  );
                  context.read<SettingsBloc>().add(
                    SettingsStarted(user: state.user),
                  );
                } else if (state is AuthLoading) {
                  pushNotificationService.unbindUser();
                  unawaited(
                    context.read<DeviceSessionService>().stopMonitoring(),
                  );
                } else if (state is AuthUnauthenticated) {
                  pushNotificationService.unbindUser();
                  context.read<DeviceSessionService>().reset();
                  context.read<ProfileBloc>().add(const ProfileCleared());
                  context.read<SettingsBloc>().add(const SettingsCleared());

                  _navigatorKey.currentState?.popUntil(
                    (route) => route.isFirst,
                  );
                  if (_revokedSignOutPending) {
                    _revokedSignOutPending = false;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final navCtx = _navigatorKey.currentContext;
                      if (navCtx != null && navCtx.mounted) {
                        ZSnackBar.warning(
                          navCtx,
                          'Bu qurilmadagi sessiya boshqa qurilmadan yakunlandi.',
                          title: 'Sessiya yakunlandi',
                        );
                      }
                    });
                  }
                }
              },
            ),
          ],
          child: BlocBuilder<SettingsBloc, SettingsState>(
            builder: (context, settingsState) {
              final mode = settingsState.data.themeMode;
<<<<<<< HEAD
       
=======
>>>>>>> 5757a851746b0b298c7da7b3dc5b0b66059e3a37
              Z.brightness = _brightnessFor(mode);
              Z.skin = settingsState.data.appDesign;

              return AppLocaleScope(
                language: settingsState.data.language,
                child: ZLogoStyleScope(
                style: settingsState.data.logoStyle,
                child: MaterialApp(
                  navigatorKey: _navigatorKey,
                  debugShowCheckedModeBanner: false,
                  locale: settingsState.data.language.locale,
                  theme: Z.lightTheme(),
                  darkTheme: Z.darkTheme(),
                  themeMode: _themeModeFor(mode),
                  themeAnimationDuration: const Duration(milliseconds: 260),
                  themeAnimationCurve: Curves.easeOutCubic,
                  builder: (context, child) {
                    final content = child ?? const SizedBox.shrink();
                    final hinge = ZDisplayInsets.hingeOf(context);
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(gradient: Z.ambientGradient),
                      child: hinge == EdgeInsets.zero
                          ? content
                          : Padding(
                              padding: hinge,
                              child: MediaQuery.removePadding(
                                context: context,
                                removeLeft: hinge.left > 0,
                                removeTop: hinge.top > 0,
                                removeRight: hinge.right > 0,
                                removeBottom: hinge.bottom > 0,
                                child: content,
                              ),
                            ),
                    );
                  },
                  home: const AuthGate(),
                ),
               );
              ),
            },
          ),
        ),
      ),
    );
  }

  Brightness _brightnessFor(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return Brightness.light;
      case AppThemeMode.dark:
        return Brightness.dark;
      case AppThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
  }

  ThemeMode _themeModeFor(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
        return ThemeMode.dark;
      case AppThemeMode.system:
        return ThemeMode.system;
    }
  }
}
