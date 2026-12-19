import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/service/auth_service.dart';
import 'package:share_moment/src/features/auth/repository/auth_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required this._authRepository})
      : super(const AuthInitial()) {
    on<AuthStarted>(_onStarted);
    on<_AuthUserChanged>(_onUserChanged);
    on<AuthSignInWithEmailRequested>(_onSignInWithEmail);
    on<AuthSignUpWithEmailRequested>(_onSignUpWithEmail);
    on<AuthSignInWithGoogleRequested>(_onSignInWithGoogle);
    on<AuthSignInWithFacebookRequested>(_onSignInWithFacebook);
    on<AuthSignOutRequested>(_onSignOut);
  }

  final AuthRepository _authRepository;
  StreamSubscription<User?>? _authSubscription;

  Future<void> _onStarted(
    AuthStarted event,
    Emitter<AuthState> emit,
  ) async {
    await _authSubscription?.cancel();
    _authSubscription = _authRepository.authStateChanges.listen(
      (user) => add(_AuthUserChanged(user)),
    );
  }

  void _onUserChanged(
    _AuthUserChanged event,
    Emitter<AuthState> emit,
  ) {
    final user = event.user;
    if (user != null) {
      if (state is AuthAuthenticated &&
          (state as AuthAuthenticated).user.uid == user.uid) {
        return;
      }
      emit(AuthAuthenticated(user));
    } else {
      if (state is AuthLoading || state is AuthFailure) return;
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onSignInWithEmail(
    AuthSignInWithEmailRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _runAuthAction(
      emit,
      () => _authRepository.signInWithEmail(
        email: event.email,
        password: event.password,
      ),
    );
  }

  Future<void> _onSignUpWithEmail(
    AuthSignUpWithEmailRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _runAuthAction(
      emit,
      () => _authRepository.signUpWithEmail(
        email: event.email,
        password: event.password,
        username: event.username,
      ),
    );
  }

  Future<void> _onSignInWithGoogle(
    AuthSignInWithGoogleRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _runAuthAction(emit, _authRepository.signInWithGoogle);
  }

  Future<void> _onSignInWithFacebook(
    AuthSignInWithFacebookRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _runAuthAction(emit, _authRepository.signInWithFacebook);
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await _authRepository.signOut();
      emit(const AuthUnauthenticated());
    } catch (e) {
      emit(AuthFailure(e.toString()));
    }
  }

  Future<void> _runAuthAction(
    Emitter<AuthState> emit,
    Future<User?> Function() action,
  ) async {
    emit(const AuthLoading());
    try {
      final user = await action();
      if (user != null) {
        emit(AuthAuthenticated(user));
      } else {
        // Foydalanuvchi Google/Facebook oynasini bekor qilgan bo'lsa
        emit(const AuthUnauthenticated());
      }
    } on AuthException catch (e) {
      emit(AuthFailure(e.message));
    } catch (e) {
      emit(AuthFailure('Kutilmagan xatolik: $e'));
    }
  }

  @override
  Future<void> close() async {
    await _authSubscription?.cancel();
    return super.close();
  }
}