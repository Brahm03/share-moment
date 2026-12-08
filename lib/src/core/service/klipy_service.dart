import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Одна GIF-картинка из KLIPY.
class GifItem {
  const GifItem({
    required this.id,
    required this.previewUrl,
    required this.url,
    this.width,
    this.height,
  });

  final String id;

  /// Небольшая версия для сетки выбора.
  final String previewUrl;

  /// Полноразмерная (или «downsized») версия для карточки комментария.
  final String url;

  final double? width;
  final double? height;

  double get aspectRatio {
    final w = width;
    final h = height;
    if (w == null || h == null || w <= 0 || h <= 0) return 1;
    return (w / h).clamp(0.4, 2.5);
  }
}

/// Безопасная для отображения ошибка KLIPY: не содержит URL с app key.
class KlipyApiException implements Exception {
  const KlipyApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Клиент KLIPY GIF API для трендовых GIF и поиска.
///
/// KLIPY app keys identify client integrations and are public in mobile builds.
class KlipyService {
  KlipyService({http.Client? client, String? appKey})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _appKey = (appKey ?? _defaultAppKey).trim();

  static const String _host = 'api.klipy.com';
  static const Duration _timeout = Duration(seconds: 15);
  static const String _defaultAppKey = String.fromEnvironment(
    'KLIPY_API_KEY',
    defaultValue:
        'YjmN7pVs5p0ZqxrknAsR0xD6reJhXt5KyKoZ6rKFrxsB8aKBuQh4DgQn5QYvpLpH',
  );

  /// Трендовые GIF (используется, когда поисковый запрос пуст).
  Future<List<GifItem>> trending({int limit = 30}) {
    return _fetch('trending', _query(limit: limit));
  }

  /// Поиск GIF по запросу [query].
  Future<List<GifItem>> search(String query, {int limit = 30}) {
    final q = query.trim();
    if (q.isEmpty) return trending(limit: limit);
    return _fetch('search', _query(limit: limit, query: q));
  }

  final http.Client _client;
  final bool _ownsClient;
  final String _appKey;

  Map<String, String> _query({required int limit, String? query}) => {
    'page': '1',
    'per_page': '${limit.clamp(8, 50)}',
    'locale': 'ru_RU',
    'format_filter': 'gif',
    'content_filter': 'medium',
    'q': query ?? '',
  };

  Future<List<GifItem>> _fetch(
    String endpoint,
    Map<String, String> query,
  ) async {
    if (_appKey.isEmpty) {
      throw const KlipyApiException(
        'KLIPY app key не задан. Проверьте конфигурацию приложения.',
      );
    }

    final uri = Uri.https(
      _host,
      '/api/v1/${Uri.encodeComponent(_appKey)}/gifs/$endpoint',
      query,
    );
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      final message = switch (response.statusCode) {
        401 ||
        403 => 'KLIPY не принял app key. Проверьте ключ в кабинете KLIPY.',
        429 => 'KLIPY временно ограничил запросы. Попробуйте чуть позже.',
        _ => 'KLIPY вернул ошибку ${response.statusCode}.',
      };
      throw KlipyApiException(message);
    }

    final Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw const KlipyApiException('KLIPY вернул некорректный ответ.');
    }
    if (body['result'] != true) {
      throw const KlipyApiException('KLIPY не смог выполнить запрос.');
    }

    final payload = body['data'];
    final data = payload is Map ? payload['data'] : null;
    if (data is! List) {
      throw const KlipyApiException('KLIPY вернул неожиданный формат GIF.');
    }

    final items = <GifItem>[];
    for (final raw in data) {
      final item = _parse(raw);
      if (item != null) items.add(item);
    }
    return items;
  }

  GifItem? _parse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id']?.toString();
    final file = raw['file'];
    if (id == null || file is! Map) return null;

    Map? media(String size) {
      final variant = file[size];
      if (variant is! Map) return null;
      final gif = variant['gif'];
      if (gif is Map && gif['url'] is String) return gif;
      final webp = variant['webp'];
      if (webp is Map && webp['url'] is String) return webp;
      return null;
    }

    final previewData =
        media('xs') ?? media('sm') ?? media('md') ?? media('hd');
    final fullData = media('sm') ?? media('md') ?? media('hd') ?? media('xs');
    final preview = previewData?['url'] as String?;
    final full = fullData?['url'] as String?;
    if (preview == null || full == null) return null;

    final w = double.tryParse('${previewData?['width']}');
    final h = double.tryParse('${previewData?['height']}');

    return GifItem(id: id, previewUrl: preview, url: full, width: w, height: h);
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
