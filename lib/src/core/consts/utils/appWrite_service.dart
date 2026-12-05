import 'package:appwrite/appwrite.dart';
import 'package:flutter/foundation.dart';

abstract final class AppwriteConsts {
  static const String projectId = '6b0ec80d0035618a2924';
  static const String projectName = 'SetLog';
  static const String endpoint = 'https://fra.cloud.appwrite.io/v1';

  /// Bucket, где физически хранятся фото/файлы постов.
  ///
  /// Передаётся при сборке: `--dart-define=APPWRITE_BUCKET_ID=<bucketId>`.
  static const String bucketId = String.fromEnvironment(
    'APPWRITE_BUCKET_ID',
    defaultValue: '6b12b2240039a58154a2',
  );
}

class AppwriteService {
  static final Client client = Client()
    ..setEndpoint(AppwriteConsts.endpoint)
    ..setProject(AppwriteConsts.projectId);

  static Future<void> ping() async {
    try {
      final response = await client.ping();
      debugPrint('Appwrite ping OK: $response');
    } on AppwriteException catch (e) {
      debugPrint('Appwrite ping error [${e.code}]: ${e.message}');
    }
  }
}
