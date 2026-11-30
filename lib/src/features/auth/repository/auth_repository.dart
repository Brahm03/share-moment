import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_moment/src/core/service/auth_service.dart';

abstract interface class AuthRepository {
  Stream<User?> get authStateChanges;
  User? get currentUser;

  Future<User?> signInWithEmail({
    required String email,
    required String password,
  });

  Future<User?> signUpWithEmail({
    required String email,
    required String password,
  });

  Future<User?> signInWithGoogle();
  Future<User?> signInWithApple();
  Future<void> signOut();
}

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required AuthService authService})
      : _authService = authService;

  final AuthService _authService;

  @override
  Stream<User?> get authStateChanges => _authService.authStateChanges;

  @override
  User? get currentUser => _authService.currentUser;

  @override
  Future<User?> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _authService.signInWithEmail(email: email, password: password);
  }

  @override
  Future<User?> signUpWithEmail({
    required String email,
    required String password,
  }) {
    return _authService.signUpWithEmail(email: email, password: password);
  }

  @override
  Future<User?> signInWithGoogle() => _authService.signInWithGoogle();

  @override
  Future<User?> signInWithApple() => _authService.signInWithApple();

  @override
  Future<void> signOut() => _authService.signOut();
}