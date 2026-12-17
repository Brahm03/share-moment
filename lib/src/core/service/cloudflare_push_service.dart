import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class CloudflarePushService {
  CloudflarePushService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const String _workerUrl =
      'https://fcm-push-sender.2twindev.workers.dev';

  static const String _apiSecret = 'setlog_push_9f4k2m8x';

  final FirebaseFirestore _firestore;

  Future<void> sendPushToUser({
    required String targetUid,
    required String title,
    required String body,
    Map<String, String>? data,
  }) async {
    if (targetUid.isEmpty) return;

    try {
      final userDoc =
          await _firestore.collection('users').doc(targetUid).get();
      final userData = userDoc.data();
      if (userData == null) return;

      // Sozlamalar `settings.pushNotifications` ichida saqlanadi
      final settings = userData['settings'];
      final pushEnabled = settings is Map
          ? settings['pushNotifications'] != false
          : userData['pushNotifications'] != false;
      if (!pushEnabled) return;

      final tokens = <String>{};

      final singleToken = (userData['fcmToken'] as String?)?.trim();
      if (singleToken != null && singleToken.isNotEmpty) {
        tokens.add(singleToken);
      }

      final tokenList = userData['fcmTokens'];
      if (tokenList is Iterable) {
        for (final item in tokenList) {
          final t = item?.toString().trim();
          if (t != null && t.isNotEmpty) tokens.add(t);
        }
      }

      if (tokens.isEmpty) return;

      await Future.wait(
        tokens.map(
          (token) => sendPush(
            targetToken: token,
            title: title,
            body: body,
            data: data,
          ),
        ),
      );
    } catch (e) {
      debugPrint('sendPushToUser xatosi: $e');
    }
  }

  Future<void> sendPush({
    required String targetToken,
    required String title,
    required String body,
    Map<String, String>? data,
  }) async {
    if (targetToken.isEmpty) return;

    try {
      final response = await http.post(
        Uri.parse(_workerUrl),
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': _apiSecret,
        },
        body: jsonEncode({
          'token': targetToken,
          'title': title,
          'body': body,
          'data': data ?? <String, String>{},
        }),
      );

      if (response.statusCode != 200) {
        debugPrint(
          'Cloudflare push xatosi (${response.statusCode}): ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('Cloudflare push istisno: $e');
    }
  }
}
