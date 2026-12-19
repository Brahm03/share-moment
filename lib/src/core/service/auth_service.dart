import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:share_moment/src/core/service/device_session_service.dart';
import 'package:share_moment/src/core/utils/device_info_getting.dart';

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
    FirebaseFirestore? firestore,
    FirebaseMessaging? messaging,
    DeviceSessionService? deviceSessionService,
  }) : _auth = firebaseAuth ?? FirebaseAuth.instance,
       _googleSignIn = googleSignIn ?? GoogleSignIn.instance,
       _facebookAuth = facebookAuth ?? FacebookAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _messaging = messaging ?? FirebaseMessaging.instance,
       _deviceSessionService = deviceSessionService;

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;
  final FacebookAuth _facebookAuth;
  final FirebaseFirestore _firestore;
  final FirebaseMessaging _messaging;
  final DeviceSessionService? _deviceSessionService;
  bool _isGoogleInitialized = false;

  // Google Cloud Console'dagi "Web client" ID — Android'da idToken olish uchun kerak
  static const String _googleServerClientId =
      '957426657940-j625d8d8kj2c08pksula832n1f1l2ogv.apps.googleusercontent.com';
  static const String _googleIosClientId =
      '957426657940-q4sbp4h339ccft7vs339pouc70biv9d4.apps.googleusercontent.com';

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> _ensureGoogleInitialized() async {
    if (!_isGoogleInitialized) {
      await _googleSignIn.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? _googleIosClientId
            : null,
        serverClientId: _googleServerClientId,
      );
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
    required String username,
  }) async {
    final normalized = username
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^@+'), '');
    if (!RegExp(r'^[a-z0-9._]{3,24}$').hasMatch(normalized)) {
      throw const AuthException(
        'Username 3–24 ta belgidan iborat bo‘lsin (a-z, 0-9, ., _).',
      );
    }

    final handle = '@$normalized';
    final existing = await _firestore
        .collection('users')
        .where('handle', isEqualTo: handle)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw const AuthException(
        'Bu username allaqachon mavjud. Iltimos, boshqa username kiriting.',
      );
    }

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        await user.updateDisplayName(normalized);
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'displayName': normalized,
          'handle': handle,
          'username': normalized,
          'email': user.email ?? email.trim(),
          'photoUrl': user.photoURL,
          'bannerUrl': null,
          'bannerColor': null,
          'bio': 'Setlog Creator',
          'followersCount': 0,
          'followingCount': 0,
          'momentsCount': 0,
          'totalViews': 0,
          'providers': const ['password'],
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'statusMusic': null,
          'settings': {
            'pushNotifications': true,
            'autoSaveToCameraRoll': false,
            'privateAccount': false,
            'videoQuality': 'fhd60',
            'blockedUsers': <dynamic>[],
          },
        }, SetOptions(merge: true));
      }
      return user;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapFirebaseError(e));
    }
  }

  Future<User?> signInWithGoogle() async {
    try {
      debugPrint('GOOGLE >>> 1. initialize boshlandi');
      await _ensureGoogleInitialized();

      debugPrint('GOOGLE >>> 2. authenticate chaqirildi');
      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();
      debugPrint('GOOGLE >>> 3. account tanlandi: ${googleUser.email}');

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;
      debugPrint(
        'GOOGLE >>> 4. idToken bormi: ${idToken != null && idToken.isNotEmpty}',
      );

      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          'Google ID token olinmadi. SHA-1 va google-services.json ni tekshiring.',
        );
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      debugPrint(
        'GOOGLE >>> 5. Firebase login OK: ${userCredential.user?.uid}',
      );
      return userCredential.user;
    } on GoogleSignInException catch (e) {
      debugPrint(
        'GOOGLE >>> GoogleSignInException: code=${e.code}, desc=${e.description}',
      );
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw AuthException(
        'Google xatolik (${e.code.name}): ${e.description ?? "kirib bo‘lmadi"}',
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('GOOGLE >>> FirebaseAuthException: ${e.code} -> ${e.message}');
      throw AuthException(_mapFirebaseError(e));
    } catch (e, st) {
      debugPrint('GOOGLE >>> Unknown error: $e\n$st');
      throw AuthException('Google kutilmagan xatolik: $e');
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

  Future<void> _removeFcmToken(String uid) async {
    try {
      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) return;

      await _firestore.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayRemove([token]),
      });
    } catch (_) {
      // Internet yo'q yoki hujjat topilmasa ham chiqishga to'sqinlik qilmasin
    }
  }

  Future<void> _removeCurrentSession(String uid) async {
    try {
      if (_deviceSessionService != null) {
        await _deviceSessionService.deleteCurrentSession(uid);
        return;
      }
      final meta = await getDeviceMetadata();
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('sessions')
          .doc(meta.deviceId)
          .delete();
    } catch (_) {
      // Internet yo'q yoki hujjat topilmasa ham chiqishga to'sqinlik qilmasin
    }
  }

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    // Avval autentifikatsiya bor paytda FCM token va joriy sessiyani tozalaymiz
    if (uid != null && uid.isNotEmpty) {
      await _removeFcmToken(uid);
      await _removeCurrentSession(uid);
    }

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
      'email-already-in-use' =>
        'Bu email bilan allaqachon ro‘yxatdan o‘tilgan.',
      'weak-password' => 'Parol juda zaif (kamida 6 ta belgi bo‘lsin).',
      'too-many-requests' =>
        'Juda ko‘p urinish. Birozdan so‘ng qayta urinib ko‘ring.',
      'network-request-failed' => 'Internet aloqasini tekshiring.',
      'account-exists-with-different-credential' =>
        'Bu email boshqa kirish usuli bilan bog‘langan.',
      _ => e.message ?? 'Kutilmagan xatolik yuz berdi.',
    };
  }
}