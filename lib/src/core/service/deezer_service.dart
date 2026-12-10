import 'dart:convert';

import 'package:http/http.dart' as http;

/// Ошибка музыкального сервиса, безопасная для показа пользователю.
class DeezerException implements Exception {
  const DeezerException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Один трек, полученный из Deezer.
class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationMs,
    this.coverUrl,
    this.previewUrl,
    this.trackUrl,
  });

  final String id;
  final String title;
  final String artist;
  final int durationMs;

  /// Обложка альбома.
  final String? coverUrl;

  /// 30-секундное превью (mp3) или `null`, если Deezer его не отдаёт.
  final String? previewUrl;

  /// Ссылка на трек в Deezer.
  final String? trackUrl;

  bool get hasPreview => (previewUrl ?? '').isNotEmpty;

  factory MusicTrack.fromJson(Map<String, dynamic> json) {
    final album = json['album'];
    final artist = json['artist'];

    final Object? cover = album is Map
        ? (album['cover_big'] ?? album['cover_xl'] ?? album['cover_medium'])
        : null;

    final rawPreview = json['preview']?.toString();
    final rawArtist = artist is Map ? artist['name']?.toString() : null;
    final duration = (json['duration'] as num?)?.toInt() ?? 0;

    return MusicTrack(
      id: json['id']?.toString() ?? '',
      title:
          (json['title'] ?? json['title_short'])?.toString() ?? 'Unknown track',
      artist: (rawArtist == null || rawArtist.isEmpty)
          ? 'Unknown artist'
          : rawArtist,
      durationMs: duration * 1000,
      coverUrl: cover?.toString(),
      previewUrl: (rawPreview == null || rawPreview.isEmpty)
          ? null
          : rawPreview,
      trackUrl: json['link']?.toString(),
    );
  }
}

/// Клиент Deezer: поиск треков без ключей и без входа пользователя.
///
/// Deezer отдаёт 30-секундное превью (`preview`) для большинства треков и
/// работает сразу после установки приложения.
class DeezerService {
  DeezerService({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  static const String _apiBase = 'https://api.deezer.com';
  static const Duration _timeout = Duration(seconds: 20);

  final http.Client _client;
  final bool _ownsClient;

  /// Ищет треки по запросу [query].
  Future<List<MusicTrack>> search(String query, {int limit = 30}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];

    final uri = Uri.parse('$_apiBase/search')
        .replace(queryParameters: {'q': q, 'limit': '${limit.clamp(1, 50)}'});
    final response = await _client.get(uri).timeout(_timeout);

    if (response.statusCode == 429) {
      throw const DeezerException('Слишком много запросов. Попробуйте позже.');
    }
    if (response.statusCode != 200) {
      throw DeezerException('Deezer вернул ошибку ${response.statusCode}.');
    }

    final Map<String, dynamic> body;
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw const DeezerException('Deezer вернул некорректный ответ.');
    }

    // Deezer может сообщить об ошибке в теле ответа даже со статусом 200.
    final error = body['error'];
    if (error is Map) {
      throw DeezerException(
        error['message']?.toString() ?? 'Deezer отклонил запрос.',
      );
    }

    final data = body['data'];
    if (data is! List) return const [];

    return data
        .whereType<Map>()
        .map((item) => MusicTrack.fromJson(Map<String, dynamic>.from(item)))
        .where((track) => track.id.isNotEmpty)
        .toList(growable: false);
  }

  /// Свежая ссылка на 30-секундное превью трека по его id.
  ///
  /// Deezer отдаёт превью с одноразовым токеном, который живёт всего
  /// ~15 минут, поэтому сохранённый в посте URL переиспользовать нельзя —
  /// перед воспроизведением ссылку нужно запрашивать заново.
  Future<String?> freshPreviewUrl(String trackId) async {
    final id = trackId.trim();
    if (id.isEmpty) return null;
    try {
      final uri = Uri.parse('$_apiBase/track/$id');
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is! Map) return null;
      final preview = body['preview']?.toString();
      if (preview == null || preview.isEmpty) return null;
      return preview;
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
