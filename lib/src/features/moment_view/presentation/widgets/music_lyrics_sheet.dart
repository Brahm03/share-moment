import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/lyrics_service.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';

/// Открывает экран с текстом песни в стиле Spotify.
///
/// Текст синхронизируется с реальной позицией плеера [player]: активная
/// строка — та, что звучит прямо сейчас, пауза и повтор превью
/// отслеживаются автоматически.
Future<void> showMusicLyrics(
  BuildContext context,
  MomentMusic music, {
  required AudioPlayer player,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    builder: (_) => MusicLyricsSheet(music: music, player: player),
  );
}

/// Текст песни поверх размытой обложки: строки плавно сменяют друг друга,
/// текущая — крупнее и ярче, соседние мягко растворяются по краям.
class MusicLyricsSheet extends StatefulWidget {
  const MusicLyricsSheet({
    super.key,
    required this.music,
    required this.player,
  });

  final MomentMusic music;

  /// Плеер поста — источник позиции для синхронизации текста.
  final AudioPlayer player;

  @override
  State<MusicLyricsSheet> createState() => _MusicLyricsSheetState();
}

class _MusicLyricsSheetState extends State<MusicLyricsSheet>
    with SingleTickerProviderStateMixin {
  final LyricsService _service = LyricsService();
  final List<GlobalKey> _keys = <GlobalKey>[];

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;

  List<LyricLine> _lines = const <LyricLine>[];
  int _current = 0;

  /// Сдвиг текста относительно превью. Deezer отдаёт 30 секунд из середины
  /// трека, а тайминги текста идут от начала песни, поэтому нужен поправочный
  /// сдвиг — он подбирается автоматически по припеву.
  int _offsetMs = 0;

  /// Удалось ли выровнять текст (автоматически или тапом по строке).
  bool _aligned = false;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _playingSub = widget.player.playingStream.listen((playing) {
      if (!mounted) return;
      if (playing) {
        if (!_spin.isAnimating) _spin.repeat();
      } else if (_spin.isAnimating) {
        _spin.stop();
      }
    });
    _positionSub = widget.player.positionStream.listen(_onPosition);
    _load();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _playingSub?.cancel();
    _spin.dispose();
    _service.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final lines = await _service.fetch(
        artist: widget.music.artist,
        title: widget.music.title,
        durationMs: widget.music.durationMs,
      );
      if (!mounted) return;
      final offset = _estimateOffsetMs(lines);
      setState(() {
        _lines = lines;
        _offsetMs = offset;
        _aligned = offset > 0;
        _loading = false;
        _keys
          ..clear()
          ..addAll(List<GlobalKey>.generate(lines.length, (_) => GlobalKey()));
        _current = _indexFor(_positionMs + offset);
      });
      if (lines.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _centerCurrent(animate: false),
        );
      }
    } on LyricsException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Не удалось загрузить текст. Проверьте интернет.';
        _loading = false;
      });
    }
  }

  int get _positionMs => widget.player.position.inMilliseconds;

  /// Каждое движение плеера пересчитывает звучащую строку текста.
  void _onPosition(Duration position) {
    if (!mounted || _lines.isEmpty) return;
    final index = _indexFor(position.inMilliseconds + _offsetMs);
    if (index == _current) return;
    setState(() => _current = index);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _centerCurrent(animate: true),
    );
  }

  /// Индекс последней строки, время которой уже наступило.
  int _indexFor(int ms) {
    var index = 0;
    for (var i = 0; i < _lines.length; i++) {
      if (_lines[i].timeMs <= ms) {
        index = i;
      } else {
        break;
      }
    }
    return index;
  }

  /// Выравнивает текст: строка [index] считается звучащей прямо сейчас.
  void _alignTo(int index) {
    if (index < 0 || index >= _lines.length) return;
    setState(() {
      _offsetMs = _lines[index].timeMs - _positionMs;
      _aligned = true;
      _current = index;
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _centerCurrent(animate: true),
    );
  }

  /// Автоматически выравнивает текст под превью.
  ///
  /// Deezer отдаёт ~30 секунд из середины трека — как правило, это припев.
  /// Припев находим в тексте как самый часто повторяющийся блок идущих подряд
  /// строк, а сдвигом считаем время его ПЕРВОГО появления. Если явного припева
  /// нет — сдвиг остаётся нулевым, и строки можно выровнять тапом по звучащей.
  int _estimateOffsetMs(List<LyricLine> lines) {
    if (lines.length < 4) return 0;
    for (final length in const [4, 3, 2]) {
      final blocks = <String, List<int>>{};
      for (var i = 0; i + length <= lines.length; i++) {
        final parts = <String>[];
        var valid = true;
        for (var j = i; j < i + length; j++) {
          final normalized = _normalize(lines[j].text);
          if (normalized.isEmpty) {
            valid = false;
            break;
          }
          parts.add(normalized);
        }
        if (!valid) continue;
        blocks.putIfAbsent(parts.join('|'), () => <int>[]).add(i);
      }

      MapEntry<String, List<int>>? best;
      for (final entry in blocks.entries) {
        if (entry.value.length < 2) continue;
        if (best == null || entry.value.length > best.value.length) {
          best = entry;
        }
      }
      if (best != null) return lines[best.value.first].timeMs;
    }
    return 0;
  }

  String _normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  /// Плавно подводит текущую строку к центру экрана.
  void _centerCurrent({required bool animate}) {
    if (_current >= _keys.length) return;
    final ctx = _keys[_current].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: animate ? const Duration(milliseconds: 650) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;

    return Container(
      height: height * 0.92,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Color(0xFF0B0B12),
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: _Backdrop(url: widget.music.coverUrl)),
          Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
          ),
          Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              _header(),
              Expanded(child: _body()),
            ],
          ),
          Positioned(
            top: 14,
            right: 14,
            child: _CloseButton(onTap: () => Navigator.of(context).maybePop()),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    final music = widget.music;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Row(
        children: [
          RotationTransition(
            turns: _spin,
            child: Container(
              width: 52,
              height: 52,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: Z.artGradient(4),
                border: Border.all(color: Colors.white24, width: 1.5),
              ),
              child: (music.coverUrl != null && music.coverUrl!.isNotEmpty)
                  ? CachedNetworkImage(
                      imageUrl: music.coverUrl!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const SizedBox.shrink(),
                      errorWidget: (_, _, _) => const _NoteIcon(),
                    )
                  : const _NoteIcon(),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ТЕКСТ ПЕСНИ',
                  style: Z
                      .text(10.5, w: FontWeight.w800, color: Z.primary)
                      .copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 5),
                Text(
                  music.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(16, w: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  music.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(
                    12.5,
                    w: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
                if (_lines.isNotEmpty && !_aligned) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Строки не совпадают? Нажмите на звучащую строку',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(10, w: FontWeight.w700, color: Z.primary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: Colors.white54,
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 34,
                color: Colors.white54,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: Z.text(13, color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _load();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    'Повторить',
                    style: Z.text(13, w: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lyrics_outlined, size: 34, color: Colors.white54),
            const SizedBox(height: 12),
            Text(
              'Текст песни не найден',
              style: Z.text(13.5, w: FontWeight.w600, color: Colors.white70),
            ),
          ],
        ),
      );
    }

    final verticalPad = MediaQuery.sizeOf(context).height * 0.32;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x00000000),
          Color(0xFF000000),
          Color(0xFF000000),
          Color(0x00000000),
        ],
        stops: [0.0, 0.2, 0.8, 1.0],
      ).createShader(rect),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(28, verticalPad, 28, verticalPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (var i = 0; i < _lines.length; i++) _line(i)],
        ),
      ),
    );
  }

  Widget _line(int index) {
    final active = index == _current;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _alignTo(index),
      child: Padding(
        key: _keys[index],
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOut,
          style: Z.text(
            active ? 23 : 19,
            w: active ? FontWeight.w800 : FontWeight.w700,
            color: active ? Colors.white : Colors.white.withValues(alpha: 0.42),
            height: 1.32,
          ),
          child: Text(_lines[index].text),
        ),
      ),
    );
  }
}

/// Размытая обложка альбома на фоне.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final cover = url;
    if (cover == null || cover.isEmpty) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B1B2E), Color(0xFF0B0B12)],
          ),
        ),
      );
    }
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 46, sigmaY: 46),
      child: CachedNetworkImage(
        imageUrl: cover,
        fit: BoxFit.cover,
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _NoteIcon extends StatelessWidget {
  const _NoteIcon();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.music_note_rounded, size: 22, color: Colors.white),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: const Icon(Icons.close_rounded, size: 19, color: Colors.white),
      ),
    );
  }
}
