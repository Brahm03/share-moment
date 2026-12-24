import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/firebase_options.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/service/auth_service.dart';
import 'package:share_moment/src/core/service/content_moderation_service.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/core/service/push_notification_service.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/display_insets.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/screens/splash_screen.dart';
import 'package:share_moment/src/features/auth/repository/auth_repository.dart';
import 'package:share_moment/src/features/chat/presentation/screens/chat_room_screen.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/src/features/notification/presentation/screens/notifications_screen.dart';
import 'package:share_moment/src/features/notification/repository/notification_repository.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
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
  try {
    await pushNotificationService.init();
  } catch (error) {
    debugPrint('Push initialization failed: $error');
  }

  runApp(MainApp(pushNotificationService: pushNotificationService));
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
    final push = widget.pushNotificationService;
    push.onOpenChat = (conversation) {
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRoomScreen(conversation: conversation),
        ),
      );
    };
    push.onOpenPost = (postId) {
      unawaited(_openPostById(postId));
    };
    push.onOpenProfile = (uid) {
      if (uid.trim().isEmpty) return;
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => UserProfileScreen(targetUid: uid.trim()),
        ),
      );
    };
    push.onOpenNotifications = () {
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
      );
    };
  }

  Future<void> _openPostById(String postId) async {
    final id = postId.trim();
    if (id.isEmpty) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('overall')
          .doc(id)
          .get();
      final data = doc.data();
      if (!mounted || !doc.exists || data == null) return;
      final post = MomentPost.fromMap(id: doc.id, map: data);
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => MomentPostDetailScreen(posts: [post]),
        ),
      );
    } catch (_) {}
  }

  @override
  void didChangePlatformBrightness() {
    super.didChangePlatformBrightness();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final push = widget.pushNotificationService;
    push.onOpenChat = null;
    push.onOpenPost = null;
    push.onOpenProfile = null;
    push.onOpenNotifications = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pushNotificationService = widget.pushNotificationService;

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<DeezerService>(
          create: (_) => DeezerService(),
          dispose: (service) => service.dispose(),
        ),
        RepositoryProvider<ContentModerationService>(
          create: (_) => ContentModerationService(),
        ),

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
                  _navigatorKey.currentState?.popUntil(
                    (route) => route.isFirst,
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
                    final lang = context.read<SettingsBloc>().state.data.language;
                    final l10n = AppLocalizations(lang);
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final navCtx = _navigatorKey.currentContext;
                      if (navCtx != null && navCtx.mounted) {
                        ZSnackBar.warning(
                          navCtx,
                          l10n.sessionEndedBody,
                          title: l10n.sessionEndedTitle,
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
                                child: MediaQuery(
                                  data: _hingeMediaQuery(context, hinge),
                                  child: content,
                                ),
                              ),
                      );
                    },
                    home: const SplashScreen(),
                  ),
                ),
              );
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

  /// Медиа-запрос для области, оставшейся после вычета петли/разрыва экрана.
  ///
  /// Обычный [Padding] лишь сжимает вёрстку, но потомки продолжают видеть
  /// исходный `MediaQuery.size` всего устройства — из-за этого адаптив считал
  /// бы ширину неверно (например, панель Duo принимал бы за широкий планшет).
  /// Здесь уменьшаем `size` на величину отступов и убираем системные вставки
  /// со стороны петли, чтобы адаптивные компоненты видели реальную ширину
  /// доступного контента.
  MediaQueryData _hingeMediaQuery(BuildContext context, EdgeInsets hinge) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final padding = media.padding;
    final viewPadding = media.viewPadding;
    final viewInsets = media.viewInsets;
    return media.copyWith(
      size: Size(
        (size.width - hinge.horizontal).clamp(0.0, double.infinity),
        (size.height - hinge.vertical).clamp(0.0, double.infinity),
      ),
      padding: EdgeInsets.fromLTRB(
        hinge.left > 0 ? 0 : padding.left,
        hinge.top > 0 ? 0 : padding.top,
        hinge.right > 0 ? 0 : padding.right,
        hinge.bottom > 0 ? 0 : padding.bottom,
      ),
      viewPadding: EdgeInsets.fromLTRB(
        hinge.left > 0 ? 0 : viewPadding.left,
        hinge.top > 0 ? 0 : viewPadding.top,
        hinge.right > 0 ? 0 : viewPadding.right,
        hinge.bottom > 0 ? 0 : viewPadding.bottom,
      ),
      viewInsets: EdgeInsets.fromLTRB(
        hinge.left > 0 ? 0 : viewInsets.left,
        hinge.top > 0 ? 0 : viewInsets.top,
        hinge.right > 0 ? 0 : viewInsets.right,
        hinge.bottom > 0 ? 0 : viewInsets.bottom,
      ),
    );
  }
}
