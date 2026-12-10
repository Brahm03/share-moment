import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/firebase_options.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/auth_service.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/device_info_getting.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/screens/auth_gate.dart';
import 'package:share_moment/src/features/auth/repository/auth_repository.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await getDeviceMetadata().then((v) {
    print('Device info >>>>> ${v.toMap()}');
  });
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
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
          create: (_) => FollowRepositoryImpl(),
          dispose: (repo) => repo.dispose(),
        ),
        RepositoryProvider<MomentRepository>(
          create: (_) => MomentRepositoryImpl(),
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
              context.read<ProfileBloc>().add(
                ProfileStarted(uid: state.user.uid, user: state.user),
              );
              context.read<SettingsBloc>().add(
                SettingsStarted(user: state.user),
              );
            } else if (state is AuthUnauthenticated) {
              context.read<ProfileBloc>().add(const ProfileCleared());
              context.read<SettingsBloc>().add(const SettingsCleared());
            }
          },
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: Z.theme(),
            home: const AuthGate(),
          ),
        ),
      ),
    );
  }
}
