import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/widgets/music_wave.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Фирменный фиолетовый Deezer.
const Color _deezerPurple = Color(0xFFA238FF);

/// Результат работы шторки выбора музыки.
///
/// `null` (сам [MusicPickerResult]) — пользователь закрыл шторку без изменений;
/// [music] == `null` — музыку нужно убрать; иначе выбран новый трек.
class MusicPickerResult {
  const MusicPickerResult(this.music);

  final MomentMusic? music;
}

/// Открывает шторку выбора музыки. Возвращает [MusicPickerResult] или `null`.
Future<MusicPickerResult?> showMusicPicker(
  BuildContext context, {
  MomentMusic? current,
}) {
  return showModalBottomSheet<MusicPickerResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (_) => MusicPickerSheet(
      deezer: context.read<DeezerService>(),
      current: current,
    ),
  );
}

/// Шторка выбора музыки из Deezer: поиск, прослушивание превью и выбор
/// трека. Оформлена в стиле Zest. Музыка доступна сразу — вход не нужен.
class MusicPickerSheet extends StatefulWidget {
  const MusicPickerSheet({super.key, required this.deezer, this.current});

  final DeezerService deezer;
  final MomentMusic? current;

  @override
  State<MusicPickerSheet> createState() => _MusicPickerSheetState();
}

class _MusicPickerSheetState extends State<MusicPickerSheet> {
  static const List<String> _collections = <String>[
    'Top hits',
    'Lo-fi beats',
    'Hip-hop',
    'Indie pop',
    'Rock classics',
    'Jazz',
    'Electronic',
    'Chill acoustic',
  ];

  final TextEditingController _search = TextEditingController();
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _playerSub;
  Timer? _debounce;

  int _generation = 0;
  bool _loading = true;
  String? _error;
  List<MusicTrack> _tracks = const [];

  String? _playingId;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen(_onPlayerState);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _runSearch(_collections.first);
    });
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _playerSub?.cancel();
    _player.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onPlayerState(PlayerState state) {
    if (!mounted) return;
    if (state.processingState == ProcessingState.completed) {
      _player.pause();
      _player.seek(Duration.zero);
      setState(() {
        _playingId = null;
        _isPlaying = false;
      });
      return;
    }
    if (state.playing != _isPlaying) {
      setState(() => _isPlaying = state.playing);
    }
  }

  // ---- Search -------------------------------------------------------------

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 420),
      () => _runSearch(value),
    );
  }

  void _loadCollection(String query) {
    _search.text = query;
    _search.selection = TextSelection.collapsed(offset: query.length);
    _runSearch(query);
  }

  Future<void> _runSearch(String query) async {
    final q = query.trim();
    final generation = ++_generation;

    if (q.isEmpty) {
      setState(() {
        _tracks = const [];
        _loading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final tracks = await widget.deezer.search(q, limit: 30);
      if (!mounted || generation != _generation) return;
      setState(() {
        _tracks = tracks;
        _loading = false;
      });
    } on DeezerException catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e.message;
        _loading = false;
        _tracks = const [];
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = 'Не удалось выполнить поиск. Проверьте интернет.';
        _loading = false;
        _tracks = const [];
      });
    }
  }

  // ---- Preview ------------------------------------------------------------

  Future<void> _togglePreview(MusicTrack track) async {
    final url = track.previewUrl;
    if (url == null || url.isEmpty) return;
    try {
      if (_playingId == track.id) {
        if (_player.playing) {
          await _player.pause();
        } else {
          await _player.play();
        }
        return;
      }
      setState(() {
        _playingId = track.id;
        _isPlaying = true;
      });
      await _player.setUrl(url);
      await _player.play();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _playingId = null;
        _isPlaying = false;
      });
      final detail = kDebugMode ? '\n$e' : '';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Z.ink,
            content: Text(
              'Не удалось воспроизвести превью$detail',
              style: Z.text(13, w: FontWeight.w600, color: Z.onPrimary),
            ),
          ),
        );
    }
  }

  // ---- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.86;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Z.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(top: BorderSide(color: Z.ink, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Z.line,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            _buildHeader(),
            const ZDash(),
            _buildSearchBar(),
            Flexible(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.04),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: _buildContent(),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _deezerPurple,
              shape: BoxShape.circle,
              border: Border.all(color: Z.ink, width: 2),
            ),
            child: const Center(child: _DeezerGlyph(size: 20)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Music', style: Z.display(21)),
                const SizedBox(height: 2),
                Text(
                  'Add a track to your moment',
                  style: Z.text(12, color: Z.ink2),
                ),
              ],
            ),
          ),
          ZIconButton(
            icon: Icons.close_rounded,
            size: 38,
            iconSize: 18,
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Z.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Z.ink, width: 1.6),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, size: 18, color: Z.ink2),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: _onQueryChanged,
                onSubmitted: _runSearch,
                textInputAction: TextInputAction.search,
                style: Z.text(13.5, w: FontWeight.w600),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Search songs or artists',
                  hintStyle: Z.text(13.5, color: Z.ink3),
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            if (_search.text.isNotEmpty)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _search.clear();
                  _onQueryChanged('');
                },
                child: const Icon(Icons.close_rounded, size: 17, color: Z.ink3),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return ListView.separated(
        key: const ValueKey('loading'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        itemCount: 7,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => const _TrackSkeleton(),
      );
    }

    if (_error != null) {
      return ListView(
        key: const ValueKey('error'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        children: [
          _ErrorCard(message: _error!, onRetry: () => _runSearch(_search.text)),
        ],
      );
    }

    if (_tracks.isEmpty) {
      return ListView(
        key: const ValueKey('collections'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        children: [
          Text('Подборки', style: Z.text(12.5, w: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final label in _collections)
                _CollectionChip(
                  label: label,
                  onTap: () => _loadCollection(label),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Center(
            child: Column(
              children: [
                const Icon(
                  Icons.travel_explore_rounded,
                  size: 34,
                  color: Z.ink3,
                ),
                const SizedBox(height: 8),
                Text(
                  'Найдите трек или выберите подборку',
                  style: Z.text(12.5, w: FontWeight.w600, color: Z.ink3),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      key: const ValueKey('results'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
      itemCount: _tracks.length,
      itemBuilder: (context, i) {
        final track = _tracks[i];
        final id = track.id;
        return _StaggeredItem(
          index: i,
          child: _TrackTile(
            track: track,
            selected: widget.current?.id == id,
            playing: _playingId == id && _isPlaying,
            onSelect: () =>
                Navigator.of(context).pop(MusicPickerResult(_toMusic(track))),
            onToggle: () => _togglePreview(track),
          ),
        );
      },
    );
  }

  Widget _buildFooter() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Z.line2)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        children: [
          if (widget.current != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () =>
                  Navigator.of(context).pop(const MusicPickerResult(null)),
              child: Row(
                children: [
                  const Icon(
                    Icons.delete_outline_rounded,
                    size: 17,
                    color: Z.danger,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Remove music',
                    style: Z.text(12.5, w: FontWeight.w800, color: Z.danger),
                  ),
                ],
              ),
            ),
          const Spacer(),
          const Icon(Icons.graphic_eq_rounded, size: 14, color: Z.ink3),
          const SizedBox(width: 5),
          Text(
            'Powered by Deezer',
            style: Z.text(10, w: FontWeight.w700, color: Z.ink3),
          ),
        ],
      ),
    );
  }

  MomentMusic _toMusic(MusicTrack track) {
    return MomentMusic(
      id: track.id,
      title: track.title,
      artist: track.artist,
      coverUrl: track.coverUrl,
      previewUrl: track.previewUrl,
      spotifyUrl: track.trackUrl,
      durationMs: track.durationMs,
    );
  }
}

// ---- Small parts ----------------------------------------------------------

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 32, color: Z.ink2),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Z.text(13, color: Z.ink2, height: 1.4),
          ),
          const SizedBox(height: 14),
          ZButton(
            tone: ZTone.primary,
            small: true,
            icon: Icons.refresh_rounded,
            label: 'Повторить',
            onTap: onRetry,
          ),
        ],
      ),
    );
  }
}

class _CollectionChip extends StatelessWidget {
  const _CollectionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ZBlock(
        radius: 999,
        lip: 2,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome_rounded, size: 14, color: Z.primary),
            const SizedBox(width: 7),
            Text(label, style: Z.text(12.5, w: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.track,
    required this.selected,
    required this.playing,
    required this.onSelect,
    required this.onToggle,
  });

  final MusicTrack track;
  final bool selected;
  final bool playing;
  final VoidCallback onSelect;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: selected ? Z.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? Z.ink : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              _Cover(track: track, playing: playing),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.text(14, w: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.text(12, w: FontWeight.w600, color: Z.ink2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PreviewButton(
                enabled: track.hasPreview,
                playing: playing,
                onTap: onToggle,
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: selected
                    ? const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(
                          Icons.check_circle_rounded,
                          color: Z.primary,
                          size: 22,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.track, required this.playing});

  final MusicTrack track;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final cover = track.coverUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: Z.surface2,
          border: Border.all(color: Z.ink, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null && cover.isNotEmpty)
              CachedNetworkImage(
                imageUrl: cover,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ShimmerBox(radius: 0),
                errorWidget: (_, _, _) => const _CoverFallback(),
              )
            else
              const _CoverFallback(),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: playing ? 1 : 0,
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.45),
                child: const Center(
                  child: MusicWave(color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: Z.artGradient(4)),
      child: const Center(
        child: Icon(Icons.music_note_rounded, size: 22, color: Z.artInk),
      ),
    );
  }
}

class _PreviewButton extends StatelessWidget {
  const _PreviewButton({
    required this.enabled,
    required this.playing,
    required this.onTap,
  });

  final bool enabled;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: !enabled ? Z.surface2 : (playing ? Z.primary : Z.surface),
          shape: BoxShape.circle,
          border: Border.all(color: enabled ? Z.ink : Z.line, width: 1.6),
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Icon(
              !enabled
                  ? Icons.volume_off_rounded
                  : (playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              key: ValueKey('$enabled-$playing'),
              size: 20,
              color: !enabled ? Z.ink3 : (playing ? Z.onPrimary : Z.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackSkeleton extends StatelessWidget {
  const _TrackSkeleton();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const ShimmerBox(radius: 14, width: 52, height: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ShimmerBox(radius: 6, width: 160, height: 13),
              const SizedBox(height: 8),
              const ShimmerBox(radius: 6, width: 100, height: 11),
            ],
          ),
        ),
      ],
    );
  }
}

/// Плавное появление элемента списка снизу вверх с задержкой по индексу.
class _StaggeredItem extends StatefulWidget {
  const _StaggeredItem({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<_StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOut,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.14),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    final delay = Duration(milliseconds: widget.index.clamp(0, 9) * 45);
    Future<void>.delayed(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Логотип Deezer: три горизонтальные полосы разной ширины.
class _DeezerGlyph extends StatelessWidget {
  const _DeezerGlyph({this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DeezerGlyphPainter(Colors.white),
    );
  }
}

class _DeezerGlyphPainter extends CustomPainter {
  _DeezerGlyphPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    const widths = <double>[0.50, 0.80, 0.66];
    final barH = w * 0.15;
    final gap = w * 0.11;
    final totalH = widths.length * barH + (widths.length - 1) * gap;
    var top = (w - totalH) / 2;

    for (final factor in widths) {
      final barW = w * factor;
      final left = (w - barW) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barW, barH),
          Radius.circular(barH / 2),
        ),
        paint,
      );
      top += barH + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DeezerGlyphPainter old) => old.color != color;
}
