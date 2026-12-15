import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/widgets/z_app_icon.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/share_moment/presentation/widgets/music_picker_sheet.dart';
import 'package:share_moment/widgets/music_wave.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Трек-статус профиля.
///
/// Если [editable] == true, пользователь может задать/сменить трек: по тапу
/// открывается шторка выбора музыки. Иначе блок доступен только для чтения и
/// показывает статус другим пользователям.
class ProfileMusicStatus extends StatefulWidget {
  const ProfileMusicStatus({
    super.key,
    required this.music,
    this.editable = false,
    this.onChanged,
  });

  final MomentMusic? music;
  final bool editable;
  final ValueChanged<MomentMusic?>? onChanged;

  @override
  State<ProfileMusicStatus> createState() => _ProfileMusicStatusState();
}

class _ProfileMusicStatusState extends State<ProfileMusicStatus> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _playerSub;

  /// URL, загруженный в плеер (чтобы не перезагружать трек на каждый тап).
  String? _loadedUrl;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen(_onPlayerState);
  }

  @override
  void didUpdateWidget(covariant ProfileMusicStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    // При смене трека останавливаем превью и забываем загруженный URL.
    if (oldWidget.music?.id != widget.music?.id) {
      _stopPreview();
    }
  }

  @override
  void dispose() {
    _playerSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  void _onPlayerState(PlayerState state) {
    if (!mounted) return;
    if (state.processingState == ProcessingState.completed) {
      _player.pause();
      _player.seek(Duration.zero);
      if (_isPlaying) setState(() => _isPlaying = false);
      return;
    }
    if (state.playing != _isPlaying) {
      setState(() => _isPlaying = state.playing);
    }
  }

  void _stopPreview() {
    _loadedUrl = null;
    _player.stop();
    if (mounted && _isPlaying) setState(() => _isPlaying = false);
  }

  Future<void> _togglePreview() async {
    final music = widget.music;
    final url = music?.previewUrl;
    if (url == null || url.isEmpty) return;
    try {
      if (_loadedUrl == url && _player.playing) {
        await _player.pause();
        return;
      }
      if (_loadedUrl != url) {
        _loadedUrl = url;
        await _player.setUrl(url);
        final start = music?.trimStart;
        final end = music?.trimEnd;
        if (start != null || end != null) {
          await _player.setClip(start: start, end: end);
        }
      }
      await _player.play();
    } catch (_) {
      // Превью может быть недоступно — просто останавливаемся.
      if (mounted) setState(() => _isPlaying = false);
    }
  }

  Future<void> _pickMusic() async {
    final result = await showMusicPicker(context, current: widget.music);
    if (result == null || !mounted) return;
    // result.music == null означает «убрать музыку».
    widget.onChanged?.call(result.music);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    final music = widget.music;
    if (music == null) {
      if (!widget.editable) {
        return const SizedBox.shrink(key: ValueKey('empty'));
      }
      return KeyedSubtree(key: const ValueKey('cta'), child: _buildCta());
    }
    return KeyedSubtree(key: ValueKey(music.id), child: _buildCard(music));
  }

  // ---- CTA (музыки нет) ---------------------------------------------------

  Widget _buildCta() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ZBlock(
          radius: 999,
          lip: 3,
          fill: Z.primarySoft,
          padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
          onTap: _pickMusic,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Z.onPrimarySoft.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: ZAppIcon(
                    ZIconGlyph.music,
                    size: 16,
                    color: Z.onPrimarySoft,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Добавить музыку в статус',
                style: Z.text(
                  13.5,
                  w: FontWeight.w800,
                  color: Z.onPrimarySoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Карточка трека (музыка есть) --------------------------------------

  Widget _buildCard(MomentMusic music) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: ZBlock(
        radius: 22,
        padding: const EdgeInsets.all(10),
        onTap: widget.editable ? _pickMusic : null,
        child: Row(
          children: [
            _Cover(music: music),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    music.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14.5, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      MusicWave(
                        size: 12,
                        color: Z.primary,
                        animate: _isPlaying,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          music.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(
                            12,
                            w: FontWeight.w600,
                            color: Z.ink2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _PlayButton(
              enabled: music.hasPreview,
              playing: _isPlaying,
              onTap: _togglePreview,
            ),
            if (widget.editable) ...[
              const SizedBox(width: 6),
              _RemoveButton(onTap: () => widget.onChanged?.call(null)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Обложка трека с плейсхолдером и фолбэком.
class _Cover extends StatelessWidget {
  const _Cover({required this.music});

  final MomentMusic music;

  @override
  Widget build(BuildContext context) {
    final cover = music.coverUrl;
    final hasCover = cover != null && cover.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Z.surface2,
          border: Border.all(color: Z.outline, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: hasCover
            ? CachedNetworkImage(
                imageUrl: cover,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ShimmerBox(radius: 0),
                errorWidget: (_, _, _) => const _CoverFallback(),
              )
            : const _CoverFallback(),
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: Z.artGradient(3)),
      child: Center(
        child: ZAppIcon(ZIconGlyph.music, size: 20, color: Z.artInk),
      ),
    );
  }
}

/// Круглая кнопка превью play/pause.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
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
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: !enabled ? Z.surface2 : (playing ? Z.primary : Z.surface),
          shape: BoxShape.circle,
          border: Border.all(color: enabled ? Z.outline : Z.line, width: 1.6),
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: ZAppIcon(
              playing ? ZIconGlyph.pause : ZIconGlyph.play,
              key: ValueKey(playing),
              size: 18,
              color: !enabled ? Z.ink3 : (playing ? Z.onPrimary : Z.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Маленькая кнопка «убрать музыку».
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Z.surface2,
          shape: BoxShape.circle,
          border: Border.all(color: Z.outline, width: 1.6),
        ),
        child: Center(
          child: ZAppIcon(ZIconGlyph.close, size: 15, color: Z.ink2),
        ),
      ),
    );
  }
}
