import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/utils/device_info_getting.dart';

class DeviceSession {
  const DeviceSession({
    required this.deviceId,
    required this.deviceName,
    required this.deviceModel,
    required this.osVersion,
    required this.countryCode,
    required this.platform,
    required this.provider,
    this.lastActiveAt,
    this.revoked = false,
  });

  final String deviceId;
  final String deviceName;
  final String deviceModel;
  final String osVersion;
  final String countryCode;
  final String platform;
  final String provider;
  final DateTime? lastActiveAt;
  final bool revoked;

  factory DeviceSession.fromDoc(DocumentSnapshot doc) {
    final raw = doc.data();
    final data =
        raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
    final ts = data['lastActiveAt'];
    return DeviceSession(
      deviceId: doc.id,
      deviceName: data['deviceName'] as String? ?? 'Unknown Device',
      deviceModel: data['deviceModel'] as String? ?? '',
      osVersion: data['osVersion'] as String? ?? '',
      countryCode: data['countryCode'] as String? ?? 'Unknown',
      platform: data['platform'] as String? ?? '',
      provider: data['provider'] as String? ?? 'Setlog',
      lastActiveAt: ts is Timestamp ? ts.toDate() : null,
      revoked: data['revoked'] == true,
    );
  }
}

class DeviceSessionService {
  DeviceSessionService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  String? _registeredUid;
  DeviceMetadata? _cachedMeta;
  StreamSubscription<DocumentSnapshot>? _sessionSub;
  bool _revokedTriggered = false;

  Future<DeviceMetadata> currentMetadata() async {
    return _cachedMeta ??= await getDeviceMetadata();
  }

  /// Akkauntga kirilganda sessiyani qayd etadi, yangi qurilma bo'lsa `Security`
  /// xabari yozadi va boshqa qurilmadan masofaviy chiqarib yuborilishni
  /// real-time kuzatib turadi.
  Future<void> registerAndMonitorSession(
    User user, {
    required VoidCallback onRevoked,
  }) async {
    if (_registeredUid == user.uid) return;
    _registeredUid = user.uid;
    _revokedTriggered = false;

    try {
      final meta = await currentMetadata();
      await _attachCrashlyticsKeys(user.uid, meta);

      final providerLabel = _providerName(user);
      final sessionRef = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('sessions')
          .doc(meta.deviceId);

      final existing = await sessionRef.get();

      if (!existing.exists) {
        await sessionRef.set({
          ...meta.toMap(),
          'provider': providerLabel,
          'revoked': false,
          'firstLoginAt': FieldValue.serverTimestamp(),
          'lastActiveAt': FieldValue.serverTimestamp(),
        });

        await _sendSecurityNotification(
          uid: user.uid,
          meta: meta,
          providerLabel: providerLabel,
        );
      } else {
        final data = existing.data() ?? const <String, dynamic>{};
        final isRevoked = data['revoked'] == true;

        if (isRevoked) {
          if (_isSignedInAfterRevoke(user, data['revokedAt'])) {
            // Avval chiqarib yuborilgan, lekin foydalanuvchi qayta login qilgan
            await sessionRef.set({
              ...meta.toMap(),
              'provider': providerLabel,
              'revoked': false,
              'revokedAt': FieldValue.delete(),
              'lastActiveAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          } else {
            // Qurilma oflayn paytida boshqa telefondan chiqarib yuborilgan
            _triggerRevoked(onRevoked);
            return;
          }
        } else {
          // `revoked` maydoniga tegmaymiz — kesh eskirgan bo'lsa serverdagi
          // `revoked: true` holatini bexosdan o'chirib yubormaslik uchun
          await sessionRef.update({
            'deviceName': meta.deviceName,
            'osVersion': meta.osVersion,
            'countryCode': meta.countryCode,
            'provider': providerLabel,
            'lastActiveAt': FieldValue.serverTimestamp(),
          });
        }
      }

      if (_registeredUid != user.uid) return;

      await _sessionSub?.cancel();
      _sessionSub = sessionRef.snapshots().listen(
        (snap) {
          if (_registeredUid != user.uid || _revokedTriggered) return;
          final data = snap.data();
          if (data == null) return;
          if (data['revoked'] == true &&
              !_isSignedInAfterRevoke(user, data['revokedAt'])) {
            _triggerRevoked(onRevoked);
          }
        },
        onError: (_) {},
      );
    } catch (e) {
      debugPrint('DeviceSessionService error: $e');
      _registeredUid = null;
    }
  }

  /// Boshqa qurilmani masofadan hisobdan chiqarib yuboradi.
  Future<void> revokeSession(String uid, String deviceId) async {
    if (uid.isEmpty || deviceId.isEmpty) return;
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .doc(deviceId)
        .set({
      'revoked': true,
      'revokedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Joriy qurilma chiqayotganda (Sign Out) o'z sessiya hujjatini tozalaydi.
  Future<void> deleteCurrentSession(String uid) async {
    if (uid.isEmpty) return;
    await stopMonitoring();
    try {
      final meta = await currentMetadata();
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

  Future<void> stopMonitoring() async {
    await _sessionSub?.cancel();
    _sessionSub = null;
  }

  void reset() {
    _registeredUid = null;
    _revokedTriggered = false;
    unawaited(stopMonitoring());
  }

  Stream<List<DeviceSession>> watchSessions(String uid) {
    if (uid.isEmpty) return Stream.value(const []);
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('sessions')
        .orderBy('lastActiveAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(DeviceSession.fromDoc)
              .where((session) => !session.revoked)
              .toList(),
        )
        .handleError((_) {});
  }

  bool _isSignedInAfterRevoke(User user, Object? revokedTs) {
    final lastSignIn = user.metadata.lastSignInTime;
    final revokedAt = revokedTs is Timestamp ? revokedTs.toDate() : null;
    if (lastSignIn == null || revokedAt == null) return false;
    return lastSignIn.isAfter(revokedAt.add(const Duration(seconds: 5)));
  }

  void _triggerRevoked(VoidCallback onRevoked) {
    if (_revokedTriggered) return;
    _revokedTriggered = true;
    unawaited(stopMonitoring());
    onRevoked();
  }

  Future<void> _sendSecurityNotification({
    required String uid,
    required DeviceMetadata meta,
    required String providerLabel,
  }) async {
    try {
      final notifRef = _firestore
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .doc('security_${meta.deviceId}');

      await notifRef.set({
        'type': NotificationType.security.name,
        'actorUid': '',
        'actorName': providerLabel,
        'commentText':
            'New login recognized from ${meta.deviceName} (${meta.countryCode})',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('DeviceSessionService security notif error: $e');
    }
  }

  Future<void> _attachCrashlyticsKeys(String uid, DeviceMetadata meta) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return;
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setUserIdentifier(uid);
      await crashlytics.setCustomKey('device_name', meta.deviceName);
      await crashlytics.setCustomKey('device_model', meta.deviceModel);
      await crashlytics.setCustomKey('os_version', meta.osVersion);
      await crashlytics.setCustomKey('country_code', meta.countryCode);
    } catch (_) {}
  }

  String _providerName(User user) {
    final ids = user.providerData.map((p) => p.providerId).toSet();
    if (ids.contains('google.com')) return 'Google Sign-In';
    if (ids.contains('apple.com')) return 'Sign in with Apple';
    if (ids.contains('facebook.com')) return 'Facebook Login';
    return 'Setlog Security';
  }
}