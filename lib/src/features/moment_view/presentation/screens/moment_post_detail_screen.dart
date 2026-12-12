import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/comment_composer.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/comment_thread.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/post_actions_bar.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/widgets/music_lyrics_sheet.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';

import '../../../../../widgets/zest_widgets.dart';

/// Полноэкранный просмотр постов в стиле Reels: медиа на весь экран поверх
/// заблюренной подложки, вертикальные действия справа и свайп вверх/вниз
/// для перехода между постами. Комментарии открываются в заблюренной панели.
class MomentPostDetailScreen extends StatefulWidget {
  const MomentPostDetailScreen({
    super.key,
    required this.posts,
    this.initialIndex = 0,
  });

  /// Посты для вертикальной прокрутки. Если открывается один пост, передаётся
  /// список из одного элемента.
  final List<MomentPost> posts;
  final int initialIndex;

  @override
  State<MomentPostDetailScreen> createState() => _MomentPostDetailScreenState();
}

class _MomentPostDetailScreenState extends State<MomentPostDetailScreen> {
  late final PageController _pager = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final posts = widget.posts;
    if (posts.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text(
            'Пост недоступен',
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pager,
            scrollDirection: Axis.vertical,
            onPageChanged: (i) => setState(() => _index = i),
            itemCount: posts.length,
            itemBuilder: (context, i) => _PostStage(
              key: ValueKey(posts[i].id),
              post: posts[i],
              active: i == _index,
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: _TopBar(),
          ),
        ],
      ),
    );
  }
}

/// Верхняя панель: только кнопка возврата, чтобы ничто не перекрывало кадр.
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: _GlassCircle(
            onTap: () => Navigator.of(context).maybePop(),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

/// Один пост на весь экран.
class _PostStage extends StatefulWidget {
  const _PostStage({super.key, required this.post, required this.active});

  final MomentPost post;

  /// Слайд сейчас на экране: музыка играет только у активного поста.
  final bool active;

  @override
  State<_PostStage> createState() => _PostStageState();
}

class _PostStageState extends State<_PostStage> {
  bool _descExpanded = false;
  late int _commentCount = widget.post.commentsCount;
  late int _viewsCount = widget.post.viewsCount;

  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _playerSub;
  StreamSubscription<int>? _viewsSub;
  StreamSubscription<int>? _commentsSub;
  String? _loadedUrl;

  /// Рабочая ссылка на превью — уже со свежим токеном Deezer.
  String? _activeUrl;
  bool _musicPlaying = false;

  /// Музыка на паузе после касания фото — тогда по центру виден знак.
  bool _pausedByTap = false;

  bool get _hasMusic {
    final music = widget.post.music;
    return music != null && music.hasPreview;
  }

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen(_onPlayerState);
    _viewsSub = context
        .read<MomentRepository>()
        .viewsCountStream(widget.post.id)
        .listen((count) {
          if (mounted && count != _viewsCount) {
            setState(() => _viewsCount = count);
          }
        });
    _commentsSub = context
        .read<MomentRepository>()
        .commentsCountStream(widget.post.id)
        .listen((count) {
          if (mounted && count != _commentCount) {
            setState(() => _commentCount = count);
          }
        });
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _playMusic();
      });
      _registerView();
    }
  }

  @override
  void didUpdateWidget(covariant _PostStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _pausedByTap = false;
      _playMusic();
      _registerView();
    } else if (!widget.active && oldWidget.active) {
      _stopMusic();
    }
  }

  /// Засчитывает просмотр при каждом показе слайда, в том числе при возврате
  /// к нему свайпом: повторный показ поста даёт новый просмотр.
  void _registerView() {
    if (!widget.active || widget.post.id.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    context.read<MomentRepository>().registerView(
          postId: widget.post.id,
          viewerUid: user.uid,
          authorUid: widget.post.userId,
        );
  }

  @override
  void dispose() {
    _playerSub?.cancel();
    _viewsSub?.cancel();
    _commentsSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  void _onPlayerState(PlayerState state) {
    if (!mounted) return;
    if (state.playing != _musicPlaying) {
      setState(() => _musicPlaying = state.playing);
    }
  }

  /// Запускает превью трека с начала и зацикливает его, пока пост на экране.
  ///
  /// Ссылка Deezer содержит токен с коротким сроком жизни (~15 минут),
  /// поэтому сохранённый в посте URL переиспользовать нельзя: перед
  /// воспроизведением запрашиваем свежую ссылку по id трека. Если она
  /// всё же устарела — пробуем ещё раз с новой.
  Future<void> _playMusic() async {
    if (!_hasMusic || !mounted) return;
    for (var attempt = 0; attempt < 2; attempt++) {
      final url = _activeUrl ?? await _freshPreviewUrl();
      if (!mounted || url == null || url.isEmpty) return;
      try {
        if (_loadedUrl != url) {
          await _player.setUrl(url);
          await _player.setLoopMode(LoopMode.one);
          _loadedUrl = url;
        }
        _activeUrl = url;
        await _player.play();
        return;
      } catch (e) {
        debugPrint('Moment music failed: post=${widget.post.id}, error=$e');
        // Токен мог истечь — сбрасываем и запрашиваем свежую ссылку.
        _activeUrl = null;
        _loadedUrl = null;
      }
    }
  }

  /// Свежая ссылка на превью (токен Deezer живёт ~15 минут).
  Future<String?> _freshPreviewUrl() async {
    if (!mounted) return null;
    final music = widget.post.music;
    if (music == null) return null;
    final fresh = await context.read<DeezerService>().freshPreviewUrl(music.id);
    return (fresh != null && fresh.isNotEmpty) ? fresh : music.previewUrl;
  }

  Future<void> _stopMusic() async {
    try {
      await _player.pause();
      await _player.seek(Duration.zero);
    } catch (_) {
      // Плеер мог ещё не получить источник — останавливать нечего.
    }
  }

  /// Касание по фото: пауза и знак по центру, повторное — продолжить.
  void _onMediaTap() {
    if (!_hasMusic) return;
    if (_pausedByTap) {
      setState(() => _pausedByTap = false);
      _playMusic();
    } else {
      setState(() => _pausedByTap = true);
      _player.pause();
    }
  }

  /// Открывает текст песни в стиле Spotify, синхронный с плеером.
  void _openLyrics() {
    final music = widget.post.music;
    if (music == null) return;
    showMusicLyrics(context, music, player: _player);
  }

  void _openComments() {
    final resume = _player.playing;
    _player.pause();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => _CommentsSheet(
        post: widget.post,
        onCount: (count) {
          if (mounted) setState(() => _commentCount = count);
        },
      ),
    ).whenComplete(() {
      if (mounted && widget.active && resume && !_pausedByTap) _playMusic();
    });
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Stack(
      fit: StackFit.expand,
      children: [
        LikeablePostMedia(
          postId: post.id,
          onTap: _onMediaTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: _BlurredBackdrop(url: post.fileUrl)),
              const _Scrim(),
              if (post.fileUrl.isEmpty)
                const _ImageUnavailable()
              else
                _ForegroundImage(post: post),
            ],
          ),
        ),
        // Еле видный знак паузы по центру, когда музыка остановлена касанием.
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                opacity: _pausedByTap ? 1 : 0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  scale: _pausedByTap ? 1 : 0.7,
                  child: Icon(
                    Icons.play_arrow_rounded,
                    size: 88,
                    color: Colors.white.withValues(alpha: 0.3),
                    shadows: const [
                      Shadow(color: Color(0x66000000), blurRadius: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 8,
          bottom: 116,
          child: Column(
            children: [
              MomentLikeButton(
                post: post,
                uid: uid,
                builder: (context, liked, count, toggle) => _VerticalAction(
                  icon: liked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: liked ? const Color(0xFFFF2D55) : Colors.white,
                  label: _countLabel(count),
                  onTap: toggle,
                ),
              ),
              const SizedBox(height: 18),
              _VerticalAction(
                icon: Icons.mode_comment_rounded,
                label: _countLabel(_commentCount),
                onTap: _openComments,
              ),
              const SizedBox(height: 18),
              _VerticalAction(
                icon: Icons.reply_rounded,
                flip: true,
                label: _countLabel(post.sharesCount),
                onTap: () => sharePost(context, post),
              ),
              const SizedBox(height: 18),
              _VerticalAction(icon: Icons.more_horiz_rounded, onTap: () {}),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 74,
          bottom: 20,
          child: _BottomInfo(
            post: post,
            viewsCount: _viewsCount,
            expanded: _descExpanded,
            onToggle: () => setState(() => _descExpanded = !_descExpanded),
          ),
        ),
        // Альбом играющего трека — в правом нижнем углу экрана.
        if (_hasMusic)
          Positioned(
            right: 12,
            bottom: 22,
            child: _MusicAction(
              music: post.music!,
              playing: _musicPlaying,
              onTap: _openLyrics,
            ),
          ),
      ],
    );
  }
}

/// Заблюренная подложка: копия медиа на весь экран, размытая до фона.
class _BlurredBackdrop extends StatelessWidget {
  const _BlurredBackdrop({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const ColoredBox(color: Color(0xFF0B1220));
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, _) => const ColoredBox(color: Color(0xFF0B1220)),
        errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFF0B1220)),
      ),
    );
  }
}

/// Затемнение сверху и снизу, чтобы текст и иконки читались на любом фото.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x73000000),
            Color(0x1A000000),
            Color(0x05000000),
            Color(0xCC000000),
          ],
          stops: [0.0, 0.3, 0.55, 1.0],
        ),
      ),
    );
  }
}

/// Само медиа: вписано целиком по центру, без обрезки.
class _ForegroundImage extends StatelessWidget {
  const _ForegroundImage({required this.post});

  final MomentPost post;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CachedNetworkImage(
        imageUrl: post.fileUrl,
        fit: BoxFit.contain,
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, error) {
          debugPrint(
            'Moment image failed: post=${post.id}, '
            'url=${post.fileUrl}, error=$error',
          );
          return const _ImageUnavailable();
        },
      ),
    );
  }
}

/// Нижний блок: автор, дата и описание с раскрытием.
class _BottomInfo extends StatelessWidget {
  const _BottomInfo({
    required this.post,
    required this.viewsCount,
    required this.expanded,
    required this.onToggle,
  });

  final MomentPost post;
  final int viewsCount;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final author = _authorOf(post);
    final description = post.description.trim();
    final shadow = const [Shadow(color: Color(0x99000000), blurRadius: 10)];
    final date = post.uploadedTime == null
        ? null
        : DateFormat('dd.MM.yyyy · HH:mm').format(post.uploadedTime!.toLocal());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Автор: аватар с мягким градиентом, имя и тонкая строка метаданных —
        // чистый оверлей в духе нативных iOS-«Reels».
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: post.userId.trim().isEmpty
              ? null
              : () => UserProfileScreen.open(context, uid: post.userId),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: Z.artGradient(0),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.6),
                  boxShadow: const [
                    BoxShadow(color: Color(0x55000000), blurRadius: 12),
                  ],
                ),
                child: Text(
                  author.substring(0, 1).toUpperCase(),
                  style: Z.text(16, w: FontWeight.w800, color: Z.artInk),
                ),
              ),
              const SizedBox(width: 11),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z
                          .text(15, w: FontWeight.w700, color: Colors.white)
                          .copyWith(shadows: shadow),
                    ),
                    const SizedBox(height: 1),
                    _MetaLine(viewsCount: viewsCount, date: date),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            description,
            maxLines: expanded ? 10 : 2,
            overflow: TextOverflow.ellipsis,
            style: Z
                .text(14, w: FontWeight.w500, color: Colors.white, height: 1.4)
                .copyWith(shadows: shadow),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                expanded ? 'свернуть' : 'ещё',
                style: Z.text(12.5, w: FontWeight.w700, color: Colors.white70),
              ),
            ),
          ),
        ],
        if (post.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in post.tags)
                Text(
                  '#$tag',
                  style: Z
                      .text(
                        12.5,
                        w: FontWeight.w700,
                        color: const Color(0xFF9FC1FF),
                      )
                      .copyWith(shadows: shadow),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Тонкая строка метаданных под именем автора: просмотры и дата через
/// разделитель — минималистично, в духе iOS.
class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.viewsCount, this.date});

  final int viewsCount;
  final String? date;

  static const _style = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    color: Colors.white70,
    shadows: [Shadow(color: Color(0x99000000), blurRadius: 8)],
  );

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.visibility_rounded,
          size: 12,
          color: Colors.white70,
          shadows: [Shadow(color: Color(0x99000000), blurRadius: 8)],
        ),
        const SizedBox(width: 4),
        Text('${_countLabel(viewsCount)} просмотров', style: _style),
        if (date != null) ...[
          Text('  ·  ', style: _style.copyWith(color: Colors.white38)),
          Flexible(
            child: Text(
              date!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style,
            ),
          ),
        ],
      ],
    );
  }
}

/// Кнопка музыки в правом нижнем углу: крутящаяся обложка-пластинка.
/// Тап открывает текст песни в стиле Spotify.
class _MusicAction extends StatefulWidget {
  const _MusicAction({
    required this.music,
    required this.playing,
    required this.onTap,
  });

  final MomentMusic music;
  final bool playing;
  final VoidCallback onTap;

  @override
  State<_MusicAction> createState() => _MusicActionState();
}

class _MusicActionState extends State<_MusicAction>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: 1.2,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.2,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 60,
    ),
  ]).animate(_bounce);

  @override
  void initState() {
    super.initState();
    if (widget.playing) _spin.repeat();
  }

  @override
  void didUpdateWidget(covariant _MusicAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!widget.playing && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cover = widget.music.coverUrl;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _bounce.forward(from: 0);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: Container(
          width: 52,
          height: 52,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.32),
            border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            boxShadow: const [
              BoxShadow(color: Color(0x40000000), blurRadius: 14),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              RotationTransition(
                turns: _spin,
                child: ClipOval(
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(gradient: Z.artGradient(4)),
                    child: (cover != null && cover.isNotEmpty)
                        ? CachedNetworkImage(
                            imageUrl: cover,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => const _CoverNote(),
                            errorWidget: (_, _, _) => const _CoverNote(),
                          )
                        : const _CoverNote(),
                  ),
                ),
              ),
              // Статичная нота по центру — подсказка, что тап открывает текст.
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  size: 12,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Заглушка обложки: нота на градиенте.
class _CoverNote extends StatelessWidget {
  const _CoverNote();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.music_note_rounded, size: 20, color: Colors.white),
    );
  }
}

/// Вертикальная кнопка действия с пружинистым отскоком при нажатии.
class _VerticalAction extends StatefulWidget {
  const _VerticalAction({
    required this.icon,
    required this.onTap,
    this.label,
    this.color = Colors.white,
    this.flip = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final Color color;
  final bool flip;

  @override
  State<_VerticalAction> createState() => _VerticalActionState();
}

class _VerticalActionState extends State<_VerticalAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: 1.26,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.26,
        end: 1,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 60,
    ),
  ]).animate(_bounce);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      widget.icon,
      size: 32,
      color: widget.color,
      shadows: const [Shadow(color: Color(0x66000000), blurRadius: 12)],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _bounce.forward(from: 0);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            widget.flip ? Transform.flip(flipX: true, child: icon) : icon,
            if (widget.label != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  widget.label!,
                  style: Z
                      .text(12.5, w: FontWeight.w800, color: Colors.white)
                      .copyWith(
                        shadows: const [
                          Shadow(color: Color(0x99000000), blurRadius: 8),
                        ],
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Полупрозрачный стеклянный круг под иконку.
class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.3),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Заблюренная панель комментариев: дерево веток, ввод и живые обновления.
class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.post, required this.onCount});

  final MomentPost post;

  /// Сообщает актуальное число комментариев — счётчик на экране обновляется.
  final ValueChanged<int> onCount;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();

  late final Stream<List<MomentComment>> _comments = context
      .read<MomentRepository>()
      .commentsStream(widget.post.id);

  StreamSubscription<List<MomentComment>>? _sub;
  List<MomentComment> _streamed = const <MomentComment>[];

  /// Комментарии, отправленные только что: показываем их сразу, а когда тот же
  /// документ придёт из Firestore — убираем локальную копию.
  final List<MomentComment> _optimistic = <MomentComment>[];

  MomentComment? _replyTo;
  bool _loaded = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _sub = _comments.listen(
      _onComments,
      onError: (_) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<MomentComment> get _merged {
    final ids = _streamed.map((c) => c.id).toSet();
    return <MomentComment>[
      ..._streamed,
      ..._optimistic.where((c) => !ids.contains(c.id)),
    ];
  }

  void _onComments(List<MomentComment> streamed) {
    if (!mounted) return;
    final ids = streamed.map((c) => c.id).toSet();
    setState(() {
      _streamed = streamed;
      _loaded = true;
      _failed = false;
      _optimistic.removeWhere((c) => ids.contains(c.id));
    });
    widget.onCount(_merged.length);
  }

  /// Тап по аватару/имени комментатора — переход в его детальный профиль.
  void _openAuthor(MomentComment comment) {
    final uid = comment.userId.trim();
    if (uid.isEmpty) return;
    UserProfileScreen.open(context, uid: uid);
  }

  void _startReply(MomentComment comment) {
    final name = comment.userName.trim().isNotEmpty
        ? comment.userName.trim()
        : 'user';
    final mention = '@$name';
    final current = _controller.text;
    final body = current.startsWith('@')
        ? current.replaceFirst(RegExp(r'^@[^\s]*\s*'), '')
        : current;
    final next = '$mention $body';
    setState(() => _replyTo = comment);
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  Future<void> _confirmDelete(MomentComment comment) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Z.outline, width: 2),
        ),
        title: Text(
          'Удалить комментарий?',
          style: Z.text(16, w: FontWeight.w800),
        ),
        content: Text(
          'Вместе с ним удалятся все ответы в этой ветке.',
          style: Z.text(13, color: Z.ink2, height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Отмена',
              style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Удалить',
              style: Z.text(13.5, w: FontWeight.w800, color: Z.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<MomentRepository>().deleteComment(
        postId: widget.post.id,
        commentId: comment.id,
        uid: uid,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Не удалось удалить: $e'),
            backgroundColor: Z.danger,
          ),
        );
    }
  }

  void _onSent(MomentComment comment) {
    setState(() {
      _replyTo = null;
      _optimistic.add(comment);
    });
    widget.onCount(_merged.length);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    final screen = MediaQuery.sizeOf(context).height;
    final height = (screen * 0.8 - insets).clamp(240.0, screen);
    final author = _authorOf(widget.post);

    return Padding(
      padding: EdgeInsets.only(bottom: insets),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: Z.surface.withValues(alpha: 0.94),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border(
                top: BorderSide(
                  color: Z.outline.withValues(alpha: 0.9),
                  width: 1.4,
                ),
              ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Z.outline.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: widget.post.userId.trim().isEmpty
                                  ? null
                                  : () => UserProfileScreen.open(
                                      context,
                                      uid: widget.post.userId,
                                    ),
                              child: Row(
                                children: [
                                  const ZAvatar(size: 42, tone: 1),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          author,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Z.display(19),
                                        ),
                                        if (widget.post.uploadedTime != null)
                                          Text(
                                            DateFormat('dd.MM.yyyy HH:mm')
                                                .format(
                                                  widget.post.uploadedTime!
                                                      .toLocal(),
                                                ),
                                            style: Z.text(
                                              12,
                                              w: FontWeight.w600,
                                              color: Z.ink2,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const ZIconButton(
                            icon: Icons.more_horiz,
                            size: 36,
                            iconSize: 19,
                          ),
                        ],
                      ),
                      if (widget.post.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          widget.post.description.trim(),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: Z.text(15, w: FontWeight.w600, height: 1.4),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                  child: Row(
                    children: [
                      Text('Комментарии', style: Z.display(20)),
                      const SizedBox(width: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(
                              scale: animation,
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            ),
                        child: ZBadge(
                          '${_merged.length}',
                          key: ValueKey(_merged.length),
                          fill: Z.primarySoft,
                          color: Z.onPrimarySoft,
                        ),
                      ),
                      const Spacer(),
                      ZIconButton(
                        icon: Icons.close_rounded,
                        size: 36,
                        iconSize: 18,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ),
                ),
                Container(height: 1, color: Z.line2),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: _failed
                        ? const _CommentsError()
                        : (!_loaded && _merged.isEmpty)
                        ? const CommentSkeleton()
                        : CommentThread(
                            comments: _merged,
                            currentUid: uid,
                            postId: widget.post.id,
                            onReply: _startReply,
                            onDelete: _confirmDelete,
                            onAuthorTap: _openAuthor,
                          ),
                  ),
                ),
                _buildComposer(uid),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(String? uid) {
    if (uid == null) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Z.surface,
          border: Border(top: BorderSide(color: Z.line)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Text(
          'Войдите, чтобы оставлять комментарии.',
          textAlign: TextAlign.center,
          style: Z.text(12.5, w: FontWeight.w600, color: Z.ink3),
        ),
      );
    }
    return CommentComposer(
      postId: widget.post.id,
      uid: uid,
      controller: _controller,
      focusNode: _focus,
      replyTo: _replyTo,
      onCancelReply: () => setState(() => _replyTo = null),
      onSent: _onSent,
    );
  }
}

class _CommentsError extends StatelessWidget {
  const _CommentsError();

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 18,
      lip: 0,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Z.secondarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.wifi_off_rounded, color: Z.onSecondarySoft),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Комментарии не загрузились. Проверьте соединение и попробуйте ещё раз.',
              style: Z.text(12.5, color: Z.ink2, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageUnavailable extends StatelessWidget {
  const _ImageUnavailable();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Z.primarySoft,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, size: 40, color: Z.ink2),
          const SizedBox(height: 8),
          Text(
            'Фото недоступно',
            style: Z.text(13, w: FontWeight.w700, color: Z.ink2),
          ),
        ],
      ),
    );
  }
}

String _authorOf(MomentPost post) {
  final name = post.authorName.trim();
  if (name.isNotEmpty) return name;
  if (post.userId.isNotEmpty) return post.userId;
  return 'Автор';
}

/// Счётчик в стиле Reels: 16,2K / 1,1M.
String _countLabel(int value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1).replaceAll('.', ',')}M';
  }
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(1).replaceAll('.', ',')}K';
  }
  return '$value';
}
