import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/screens/sign_in_screen.dart';
import 'package:share_moment/src/features/main/presentation/screens/shell.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (previous, current) =>
          current is AuthInitial ||
          current is AuthAuthenticated ||
          current is AuthUnauthenticated,
      builder: (context, state) {
        return switch (state) {
          AuthAuthenticated() => const Shell(),
          AuthUnauthenticated() => const SignInScreen(),
          _ => const Scaffold(
              backgroundColor: Z.bg,
              body: Center(child: CircularProgressIndicator()),
            ),
        };
      },
    );
  }
}