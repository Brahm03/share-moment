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

  bool get hasPreview => (previewUrl ?? '').isNotEmpty;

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
    );
  }
}
