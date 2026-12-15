/// Музыка, прикреплённая к посту. Необязательна: пост может публиковаться
/// без трека.
class MomentMusic {
  const MomentMusic({
    required this.id,
    required this.title,
    required this.artist,
    this.coverUrl,
    this.previewUrl,
    this.spotifyUrl,
    this.durationMs = 0,
    this.startMs = 0,
    this.endMs = 0,
  });

  /// Spotify track id.
  final String id;
  final String title;
  final String artist;

  /// Обложка альбома.
  final String? coverUrl;

  /// Короткое превью (mp3) или `null`, если Spotify его не отдаёт.
  final String? previewUrl;

  final String? spotifyUrl;
  final int durationMs;

  /// Начало выбранного пользователем отрезка превью (мс).
  /// 0 — играть с начала клипа.
  final int startMs;

  /// Конец выбранного отрезка превью (мс). 0 или значение, не большее
  /// [startMs], означает «играть до конца клипа».
  final int endMs;

  bool get hasPreview => (previewUrl ?? '').isNotEmpty;

  /// Выбрал ли пользователь собственный отрезок превью.
  bool get hasTrim => startMs > 0 || (endMs > 0 && endMs > startMs);

  /// Старт воспроизведения либо `null`, если отрезок играется с начала.
  Duration? get trimStart =>
      startMs > 0 ? Duration(milliseconds: startMs) : null;

  /// Конец воспроизведения либо `null`, если отрезок играется до конца.
  Duration? get trimEnd =>
      (endMs > startMs && endMs > 0) ? Duration(milliseconds: endMs) : null;

  /// Длительность в формате `3:24`.
  String get durationLabel {
    if (durationMs <= 0) return '';
    final totalSeconds = durationMs ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    if (coverUrl != null) 'cover_url': coverUrl,
    if (previewUrl != null) 'preview_url': previewUrl,
    if (spotifyUrl != null) 'spotify_url': spotifyUrl,
    'duration_ms': durationMs,
    if (startMs > 0) 'start_ms': startMs,
    if (endMs > 0) 'end_ms': endMs,
  };

  factory MomentMusic.fromJson(Map<String, dynamic> json) {
    return MomentMusic(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      artist: json['artist']?.toString() ?? '',
      coverUrl: json['cover_url'] as String?,
      previewUrl: json['preview_url'] as String?,
      spotifyUrl: json['spotify_url'] as String?,
      durationMs: (json['duration_ms'] as num?)?.toInt() ?? 0,
      startMs: (json['start_ms'] as num?)?.toInt() ?? 0,
      endMs: (json['end_ms'] as num?)?.toInt() ?? 0,
    );
  }
}
