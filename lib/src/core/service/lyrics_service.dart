import 'dart:convert';

import 'package:http/http.dart' as http;

/// Одна строка текста песни с моментом, когда она звучит.
class LyricLine {
  const LyricLine({required this.timeMs, required this.text});

  /// Время появления строки в песне, в миллисекундах.
  final int timeMs;

  final String text;
}

/// Ошибка сервиса текстов, безопасная для показа пользователю.
class LyricsException implements Exception {
  const LyricsException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Клиент текстов песен на базе открытой базы LRCLIB.
///
/// Возвращает синхронизированный текст (LRC с таймингами) или, если его нет,
/// обычный текст. Ключи и вход не нужны.
class LyricsService {
  LyricsService({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  static const String _apiBase = 'https://lrclib.net/api';
  static const Duration _timeout = Duration(seconds: 15);

  /// Как часто показывать строку, если таймингов в тексте нет.
  static const int _plainStepMs = 4000;

  final http.Client _client;
  final bool _ownsClient;

  /// Загружает текст трека [title] исполнителя [artist].
  Future<List<LyricLine>> fetch({
    required String artist,
    required String title,
    int durationMs = 0,
  }) async {
    final t = title.trim();
    if (t.isEmpty) return const [];
    final a = artist.trim();

    final uri = Uri.parse('$_apiBase/get').replace(
      queryParameters: {
        'track_name': t,
        if (a.isNotEmpty) 'artist_name': a,
        if (durationMs > 0) 'duration': '${(durationMs / 1000).round()}',
      },
    );
    final response = await _client.get(uri).timeout(_timeout);

    // 404 — просто нет текста для этого трека.
    if (response.statusCode == 404) return const [];
    if (response.statusCode != 200) {
      throw LyricsException(
        'Сервис текстов вернул ошибку ${response.statusCode}.',
      );
    }

    final Map<String, dynamic> body;
    try {
      body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw const LyricsException('Сервис текстов вернул некорректный ответ.');
    }

    final synced = body['syncedLyrics']?.toString();
    if (synced != null && synced.trim().isNotEmpty) {
      final parsed = _parseLrc(synced);
      if (parsed.isNotEmpty) return parsed;
    }

    final plain = body['plainLyrics']?.toString();
    if (plain != null && plain.trim().isNotEmpty) return _parsePlain(plain);

    return const [];
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }

  static final RegExp _lrcTag = RegExp(
    r'^\[(\d{1,2}):(\d{1,2})(?:[.:](\d{1,3}))?\](.*)$',
  );

  List<LyricLine> _parseLrc(String raw) {
    final lines = <LyricLine>[];
    for (final rawLine in raw.split('\n')) {
      final match = _lrcTag.firstMatch(rawLine.trim());
      if (match == null) continue;
      final text = (match.group(4) ?? '').trim();
      if (text.isEmpty) continue;

      final minutes = int.parse(match.group(1)!);
      final seconds = int.parse(match.group(2)!);
      var ms = (minutes * 60 + seconds) * 1000;

      final fraction = match.group(3);
      if (fraction != null) {
        final value = int.parse(fraction);
        ms += switch (fraction.length) {
          1 => value * 100,
          2 => value * 10,
          _ => value,
        };
      }
      lines.add(LyricLine(timeMs: ms, text: text));
    }
    lines.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    return lines;
  }

  List<LyricLine> _parsePlain(String raw) {
    final lines = <LyricLine>[];
    var index = 0;
    for (final rawLine in raw.split('\n')) {
      final text = rawLine.trim();
      if (text.isEmpty) continue;
      lines.add(LyricLine(timeMs: index * _plainStepMs, text: text));
      index++;
    }
    return lines;
  }
}
