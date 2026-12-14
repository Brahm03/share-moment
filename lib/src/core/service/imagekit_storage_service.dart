library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:share_moment/src/core/consts/utils/imagekit_consts.dart';

/// Результат загрузки файла в ImageKit Media Library.
class StoredFile {
  const StoredFile({required this.id, required this.url});

  /// Идентификатор файла в ImageKit (нужен для удаления через API).
  final String id;

  /// Публичный URL изображения (CDN) — пишется в Firestore (`file_url`).
  final String url;
}

/// Загрузка/удаление бинарных файлов (фото) в ImageKit.
/// Сами байты хранятся в ImageKit, а метаданные — в Firebase Firestore.
class ImageKitStorageService {
  ImageKitStorageService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  String get _authHeader {
    final credentials = base64.encode(utf8.encode('${ImageKitConsts.privateKey}:'));
    return 'Basic $credentials';
  }

  /// Загружает байты изображения в ImageKit и возвращает id + публичный URL.
  Future<StoredFile> upload({
    required Uint8List bytes,
    required String filename,
    String? contentType,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(ImageKitConsts.uploadEndpoint),
    )
      ..headers.addAll({'Authorization': _authHeader})
      ..fields.addAll({'fileName': filename, 'useUniqueFileName': 'true'})
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: contentType != null
              ? http.MediaType.parse(contentType)
              : null,
        ),
      );

    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ImageKitException(
        'Ошибка загрузки в ImageKit (${response.statusCode}): ${response.body}',
        code: response.statusCode.toString(),
      );
    }

    final data = _decodeJson(response.body);
    final fileId = data['fileId'] as String?;
    final url = data['url'] as String?;

    if (fileId == null || fileId.isEmpty || url == null || url.isEmpty) {
      throw ImageKitException(
        'ImageKit не вернул fileId или url. Ответ: ${response.body}',
      );
    }

    return StoredFile(id: fileId, url: url);
  }

  /// Удаляет файл из ImageKit по его fileId.
  /// Пробрасывает [ImageKitException], если файл не удалось удалить.
  Future<void> delete(String fileId) async {
    if (fileId.isEmpty) {
      throw ImageKitException('fileId пуст — нечего удалять');
    }
    final response = await _client.delete(
      Uri.parse(ImageKitConsts.deleteEndpoint(fileId)),
      headers: {'Authorization': _authHeader},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ImageKitException(
        'Ошибка удаления из ImageKit (${response.statusCode}): ${response.body}',
        code: response.statusCode.toString(),
      );
    }
  }

  dynamic _decodeJson(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}

class ImageKitException implements Exception {
  ImageKitException(this.message, {this.code});
  final String message;
  final String? code;

  @override
  String toString() => 'ImageKitException${code == null ? '' : '($code)'}: $message';
}
