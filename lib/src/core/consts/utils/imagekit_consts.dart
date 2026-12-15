library;

/// Настройки ImageKit — теперь сюда загружаются фото постов, аватаров и баннеров.
///
/// Ключи берутся из ImageKit Console → Developer keys.
abstract final class ImageKitConsts {
  /// Публичный ключ ImageKit (для справки и возможной доставки по URL-эндпоинту).
  static const String publicKey = 'public_jSLbmo+QGbGoCPtLKWHjcQP4waw=';

  /// Приватный ключ ImageKit. Используется как Basic Auth username при загрузке
  /// и удалении файлов через REST API.
  ///
  /// ⚠️ Безопасность: в идеале приватный ключ не должен храниться в клиентском
  /// приложении. Загрузку стоило бы проксировать через свой бэкенд. Пока ключ
  /// передан напрямую — оставляем его здесь, чтобы фото шли напрямую в ImageKit.
  static const String privateKey = 'private_oirEo7hYG7PSMNR+0K0hqebLsSQ=';

  /// Endpoint загрузки файлов в ImageKit Media Library.
  static const String uploadEndpoint =
      'https://upload.imagekit.io/api/v1/files/upload';

  /// Endpoint удаления файла по его fileId.
  static String deleteEndpoint(String fileId) =>
      'https://api.imagekit.io/v1/files/$fileId';
}
