import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    FacebookAuth? facebookAuth,
  })  : _auth = firebaseAuth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
        _facebookAuth = facebookAuth ?? FacebookAuth.instance;

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  final FacebookAuth _facebookAuth;
  bool _isGoogleInitialized = false;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> _ensureGoogleInitialized() async {
    if (!_isGoogleInitialized) {
      await _googleSignIn.initialize();
      _isGoogleInitialized = true;
    }
  }

  Future<User?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e));
    }
  }

  Future<User?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e));
    }
  }

  Future<User?> signInWithGoogle() async {
    try {
      await _ensureGoogleInitialized();

      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      return userCredential.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw const AuthException('Google orqali kirishda xatolik yuz berdi.');
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e));
    }
  }

  Future<User?> signInWithFacebook() async {
    try {
      final LoginResult result = await _facebookAuth.login(
        permissions: ['email', 'public_profile'],
      );

      if (result.status == LoginStatus.cancelled) {
        return null;
      }

      if (result.status != LoginStatus.success || result.accessToken == null) {
        throw AuthException(
          result.message ?? 'Facebook orqali kirishda xatolik yuz berdi.',
        );
      }

      final OAuthCredential credential = FacebookAuthProvider.credential(
        result.accessToken!.tokenString,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      return userCredential.user;
   } on FirebaseAuthException catch (e) {
  debugPrint('FB FirebaseAuthException: ${e.code} -> ${e.message}');
  throw AuthException(_mapFirebaseError(e));
} on AuthException catch (e) {
  debugPrint('FB AuthException: ${e.message}');
  rethrow;
} catch (e, st) {
  debugPrint('FB Unknown error: $e\n$st');
  throw AuthException('Facebook xatolik: $e');
}
  } 

  Future<void> signOut() async {
    try {
      await _ensureGoogleInitialized();
      await _googleSignIn.signOut();
    } catch (_) {
      // Boshqa provayder bilan kirgan bo'lsa chiqishga to'sqinlik qilmasin
    }
    try {
      await _facebookAuth.logOut();
    } catch (_) {
      // Facebook sessiyasi bo'lmasa chiqishga to'sqinlik qilmasin
    }
    await _auth.signOut();
  }

  String _mapFirebaseError(FirebaseAuthException e) {
    return switch (e.code) {
      'invalid-email' => 'Email manzili noto‘g‘ri formatda.',
      'user-disabled' => 'Bu hisob bloklangan.',
      'user-not-found' => 'Bunday email bilan foydalanuvchi topilmadi.',
      'wrong-password' || 'invalid-credential' => 'Email yoki parol noto‘g‘ri.',
      'email-already-in-use' => 'Bu email bilan allaqachon ro‘yxatdan o‘tilgan.',
      'weak-password' => 'Parol juda zaif (kamida 6 ta belgi bo‘lsin).',
      'too-many-requests' => 'Juda ko‘p urinish. Birozdan so‘ng qayta urinib ko‘ring.',
      'network-request-failed' => 'Internet aloqasini tekshiring.',
      'account-exists-with-different-credential' =>
        'Bu email boshqa kirish usuli bilan bog‘langan.',
      _ => e.message ?? 'Kutilmagan xatolik yuz berdi.',
    };
  }
}