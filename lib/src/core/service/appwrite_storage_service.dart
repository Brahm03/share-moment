import 'dart:typed_data';

import 'package:appwrite/appwrite.dart';
import 'package:share_moment/src/core/consts/utils/appWrite_service.dart';

/// Результат загрузки файла в Appwrite Storage.
class StoredFile {
  const StoredFile({required this.id, required this.url});

  /// Идентификатор файла в Appwrite (нужен для удаления).
  final String id;

  /// Публичный URL для просмотра файла («file_url» в Firestore).
  final String url;
}

/// Загрузка/удаление бинарных файлов (фото) в Appwrite Storage.
///
/// Сами байты фото хранятся в Appwrite, а метаданные — в Firebase Firestore.
/// Использует `InputFile.fromBytes`, поэтому работает и на web (без dart:io).
class AppwriteStorageService {
  AppwriteStorageService({Storage? storage})
      : _storage = storage ?? Storage(AppwriteService.client);

  final Storage _storage;

  /// Загружает байты изображения и возвращает id + публичный URL.
  Future<StoredFile> upload({
    required Uint8List bytes,
    required String filename,
    String? contentType,
  }) async {
    if (AppwriteConsts.bucketId.trim().isEmpty) {
      throw StateError(
        'Не задан Appwrite bucket ID. Соберите приложение с '
        '--dart-define=APPWRITE_BUCKET_ID=<ID bucket из Appwrite Console>.',
      );
    }
    final String fileId = ID.unique();
    await _storage.createFile(
      bucketId: AppwriteConsts.bucketId,
      fileId: fileId,
      file: InputFile.fromBytes(
        bytes: bytes,
        filename: filename,
        contentType: contentType,
      ),
      // Читать файл может любой — лента и профиль отображают фото публично.
      permissions: [Permission.read(Role.any())],
    );
    return StoredFile(id: fileId, url: viewUrl(fileId));
  }

  /// Удаляет файл по его id.
  Future<void> delete(String fileId) async {
    if (AppwriteConsts.bucketId.trim().isEmpty) {
      throw StateError('Не задан Appwrite bucket ID.');
    }
    await _storage.deleteFile(
      bucketId: AppwriteConsts.bucketId,
      fileId: fileId,
    );
  }

  /// Публичный URL просмотра файла.
  String viewUrl(String fileId) {
    if (AppwriteConsts.bucketId.trim().isEmpty) {
      throw StateError('Не задан Appwrite bucket ID.');
    }
    final base = AppwriteConsts.endpoint.replaceAll(RegExp(r'/+$'), '');
    return '$base/storage/buckets/${AppwriteConsts.bucketId}/files/$fileId/view'
        '?project=${AppwriteConsts.projectId}';
  }

  /// Извлекает id файла из ранее сгенерированного view-URL (`.../files/<id>/view`).
  String? fileIdFromUrl(String url) {
    final match = RegExp(r'/files/([^/]+)/view').firstMatch(url);
    return match?.group(1);
  }
}
