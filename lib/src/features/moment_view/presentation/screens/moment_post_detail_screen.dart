import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/deezer_service.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/ad_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/comment_composer.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/comment_thread.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/photo_viewer.dart';
import 'package:share_moment/src/features/moment/presentation/widgets/post_actions_bar.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/widgets/music_lyrics_sheet.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';
import 'package:share_moment/src/features/share_moment/presentation/screens/share_moment_screen.dart';
import 'package:share_moment/widgets/music_wave.dart';

import '../../../../../widgets/zest_widgets.dart';

/// Полноэкранный просмотр постов в фирменном стиле Setlog (Reels):
/// медиа на весь экран поверх заблюренной подложки, стеклянные кнопки справа,
/// живой аватар и данные автора, музыкальная плашка и свайп вверх/вниз.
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
  /// Полноэкранная реклама (Interstitial) показывается после каждых
  /// [_adInterval] просмотренных рилсов.
  static const int _adInterval = 5;

  late final int _initialReel = widget.initialIndex.clamp(
    0,
    widget.posts.isEmpty ? 0 : widget.posts.length - 1,
  );

  late final PageController _pager = PageController(initialPage: _initialReel);

  /// Индекс текущего рилса.
  late int _index = _initialReel;

  /// Номер группы по [_adInterval] рилсов. При переходе в новую группу
  /// показывается реклама; группа стартового рилса берётся текущей, чтобы
  /// реклама не появлялась сразу при открытии рилса вглубь ленты.
  late int _adGroup = _initialReel ~/ _adInterval;

  /// Просмотренные рилсы — база для проверки корректности подсчёта.
  final Set<int> _viewedReels = <int>{};

  /// Заранее загруженный полноэкранный ролик.
  InterstitialAd? _interstitial;
  bool _loadingInterstitial = false;

  @override
  void initState() {
    super.initState();
    _viewedReels.add(_initialReel);
    _preloadInterstitial();
  }

  @override
  void dispose() {
    _interstitial?.dispose();
    _pager.dispose();
    super.dispose();
  }

  /// Заранее загружает полноэкранный ролик. Вызывается при открытии экрана и
  /// сразу после закрытия предыдущего, чтобы к моменту показа объявление уже
  /// было готово и не появлялось задержек.
  void _preloadInterstitial() {
    if (_interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    AdService.instance.loadInterstitial().then((ad) {
      _loadingInterstitial = false;
      if (!mounted) {
        ad?.dispose();
        return;
      }
      if (ad == null) return;
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (ad) {
          ad.dispose();
          _preloadInterstitial();
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          ad.dispose();
          _preloadInterstitial();
        },
      );
      _interstitial = ad;
    });
  }

  void _onPageChanged(int reel) {
    setState(() => _index = reel);
    _viewedReels.add(reel);
    _maybeShowInterstitial(reel);
  }

  /// Показывает рекламу при переходе в новую группу из [_adInterval] рилсов,
  /// то есть строго после каждого пятого просмотренного рилса.
  void _maybeShowInterstitial(int reel) {
    final group = reel ~/ _adInterval;
    if (group == _adGroup) return;
    final forward = group > _adGroup;
    _adGroup = group;
    // Только при движении вперёд и когда реально просмотрено не меньше
    // [_adInterval] рилсов — защита от некорректного подсчёта.
    if (forward && _viewedReels.length >= _adInterval) _showInterstitial();
  }

  void _showInterstitial() {
    final ad = _interstitial;
    if (ad == null) {
      // Ещё не загрузилось — домотаем предзагрузку, покажем позже.
      _preloadInterstitial();
      return;
    }
    _interstitial = null;
    ad.show();
  }

  @override
  Widget build(BuildContext context) {
    final posts = widget.posts;
    if (posts.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0E17),
        body: SafeArea(
          child: Stack(
            children: [
              const Positioned(
                left: 14,
                top: 10,
                child: _BackCircle(),
              ),
              Center(
                child: Text(
                  'Пост недоступен',
                  style: Z.text(15, w: FontWeight.w700, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentPost = posts[_index];

    final Widget stage = Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pager,
          scrollDirection: Axis.vertical,
          onPageChanged: _onPageChanged,
          itemCount: posts.length,
          itemBuilder: (context, i) {
            final post = posts[i];
            return _PostStage(
              key: ValueKey(post.id),
              post: post,
              active: i == _index,
            );
          },
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: _TopBar(isPrivate: currentPost.isPrivate),
        ),
      ],
    );

    // Двухэкранный режим: слева — Reels-сцена, справа — постоянная панель
    // комментариев, разделённые ровно по физической петле.
    final Widget body = ZLayout.hasHinge(context)
        ? ZTwoPane(
            tabletStartWidth: 420,
            startPane: stage,
            endPane: _CommentsSheet(
              key: ValueKey('comments-${currentPost.id}'),
              post: currentPost,
              embedded: true,
              onCount: (_) {},
            ),
          )
        : stage;

    return Scaffold(
      backgroundColor: const Color(0xFF070A10),
      resizeToAvoidBottomInset: false,
      body: body,
    );
  }
}

class _BackCircle extends StatelessWidget {
  const _BackCircle();

  @override
  Widget build(BuildContext context) {
    return _GlassControl(
      size: 40,
      onTap: () => Navigator.of(context).maybePop(),
      child: const Icon(
        Icons.arrow_back_rounded,
        color: Colors.white,
        size: 20,
      ),
    );
  }
}

/// Верхняя панель: кнопка возврата и индикатор приватности.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.isPrivate});

  final bool isPrivate;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Row(
          children: [
            const _BackCircle(),
            const Spacer(),
            if (isPrivate)
              _GlassBadge(
                icon: Icons.lock_outline_rounded,
                label: 'Private',
              ),
          ],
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

  bool get _hasMusicMeta {
    final music = widget.post.music;
    return music != null && music.title.trim().isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _playerSub = _player.playerStateStream.listen(_onPlayerState);
    if (widget.post.id.isNotEmpty) {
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
    }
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
          final music = widget.post.music;
          final start = music?.trimStart;
          final end = music?.trimEnd;
          if (start != null || end != null) {
            await _player.setClip(start: start, end: end);
          }
          await _player.setLoopMode(LoopMode.one);
          _loadedUrl = url;
        }
        _activeUrl = url;
        await _player.play();
        return;
      } catch (e) {
        debugPrint('Moment music failed: post=${widget.post.id}, error=$e');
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

  /// Касание по фото: если открыто длинное описание — сворачиваем, иначе
  /// переключаем паузу музыки.
  void _onMediaTap() {
    if (_descExpanded) {
      setState(() => _descExpanded = false);
      return;
    }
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
      constraints: ZLayout.sheetConstraints(context),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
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

  Future<void> _openOptions() async {
    final post = widget.post;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final isOwner = currentUid != null && currentUid == post.userId;

    final action = await showModalBottomSheet<String>(
      context: context,
      constraints: ZLayout.sheetConstraints(context),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => _PostOptionsSheet(
        hasPhoto: post.fileUrl.isNotEmpty,
        hasMusic: _hasMusicMeta,
        hasAuthor: post.userId.trim().isNotEmpty,
        isOwner: isOwner,
      ),
    );

    if (!mounted || action == null) return;
    switch (action) {
      case 'author':
        if (post.userId.trim().isNotEmpty) {
          await UserProfileScreen.open(context, uid: post.userId);
        }
        break;
      case 'photo':
        if (post.fileUrl.isNotEmpty) {
          await showPhotoViewer(context, url: post.fileUrl);
        }
        break;
      case 'lyrics':
        _openLyrics();
        break;
      case 'share':
        await sharePost(context, post);
        break;
      case 'edit':
        await _player.pause();
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ShareMomentScreen(editing: post),
          ),
        );
        if (mounted && widget.active && !_pausedByTap) _playMusic();
        break;
      case 'delete':
        await _confirmDeletePost();
        break;
    }
  }

  Future<void> _confirmDeletePost() async {
    final post = widget.post;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || post.id.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Z.isVk ? 18 : 24),
          side: BorderSide(
            color: Z.isVk ? Z.cardBorder : Z.outline,
            width: Z.isVk ? 1 : 2,
          ),
        ),
        title: Text('Удалить момент?', style: Z.text(16, w: FontWeight.w800)),
        content: Text(
          'Пост исчезнет из вашего профиля и из общей ленты.',
          style: Z.text(13.5, color: Z.ink2, height: 1.4),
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
      await _stopMusic();
      await context.read<MomentRepository>().deleteMomentPost(
            uid: uid,
            postId: post.id,
            fileUrl: post.fileUrl,
            fileId: post.fileId,
          );
      if (!mounted) return;
      ZSnackBar.success(context, 'Момент удалён');
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      ZSnackBar.error(context, 'Не удалось удалить: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomBase = bottomInset + 18;
    final actionsBottom = bottomBase + (_hasMusic ? 76 : 8);

    final bool centerStage =
        ZLayout.isTablet(context) && ZLayout.widthOf(context) >= 720;

    final Widget stage = Stack(
      fit: StackFit.expand,
      children: [
        LikeablePostMedia(
          postId: post.id,
          onTap: _onMediaTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (post.fileUrl.isEmpty)
                const _ImageUnavailable()
              else
                _ForegroundImage(post: post),
            ],
          ),
        ),
        // Стеклянный знак паузы/воспроизведения по центру.
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                opacity: _pausedByTap ? 1 : 0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  scale: _pausedByTap ? 1 : 0.7,
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.4),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 42,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Вертикальная панель действий Setlog справа.
        Positioned(
          right: 12,
          bottom: actionsBottom,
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
                  active: liked,
                  label: _countLabel(count),
                  onTap: toggle,
                ),
              ),
              const SizedBox(height: 14),
              _VerticalAction(
                icon: Icons.mode_comment_rounded,
                label: _countLabel(_commentCount),
                onTap: _openComments,
              ),
              const SizedBox(height: 14),
              _VerticalAction(
                icon: Icons.reply_rounded,
                flip: true,
                label: _countLabel(post.sharesCount),
                onTap: () => sharePost(context, post),
              ),
              const SizedBox(height: 14),
              _VerticalAction(
                icon: Icons.more_horiz_rounded,
                onTap: _openOptions,
              ),
            ],
          ),
        ),
        // Нижняя информация об авторе, описании, тегах и треке.
        Positioned(
          left: 14,
          right: 78,
          bottom: bottomBase,
          child: _BottomInfo(
            post: post,
            viewsCount: _viewsCount,
            expanded: _descExpanded,
            musicPlaying: _musicPlaying,
            onToggle: () => setState(() => _descExpanded = !_descExpanded),
            onMusicTap: _openLyrics,
          ),
        ),
        // Вращающаяся обложка трека в правом нижнем углу.
        if (_hasMusic)
          Positioned(
            right: 12,
            bottom: bottomBase,
            child: _MusicAction(
              music: post.music!,
              playing: _musicPlaying,
              onTap: _openLyrics,
            ),
          ),
      ],
    );

    // Полноэкранная подложка остаётся во всю ширину. Сцену (переднее фото и
    // все органы управления) на планшете без петли центрируем в аккуратной
    // рамке, чтобы кнопки не отлетали к краям широкого экрана.
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: _BlurredBackdrop(url: post.fileUrl)),
        const _Scrim(),
        if (centerStage)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: stage,
            ),
          )
        else
          Positioned.fill(child: stage),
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
    if (url.isEmpty) return const ColoredBox(color: Color(0xFF0A0E17));
    return ClipRect(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (_, _) => const ColoredBox(color: Color(0xFF0A0E17)),
          errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFF0A0E17)),
        ),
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
            Color(0x88000000),
            Color(0x14000000),
            Color(0x00000000),
            Color(0x70000000),
            Color(0xDE000000),
          ],
          stops: [0.0, 0.24, 0.48, 0.74, 1.0],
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
        fadeInDuration: const Duration(milliseconds: 220),
        placeholder: (_, _) => Center(
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white70,
                ),
              ),
            ),
          ),
        ),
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

/// Живой поток данных автора из Firestore: аватар, имя и ник.
class _AuthorStream extends StatelessWidget {
  const _AuthorStream({required this.uid, required this.builder});

  final String uid;
  final Widget Function(BuildContext context, UserModel? user) builder;

  @override
  Widget build(BuildContext context) {
    final trimmed = uid.trim();
    if (trimmed.isEmpty) {
      return builder(context, null);
    }
    return StreamBuilder<UserModel?>(
      stream: context.read<UserFirestoreService>().watchUser(trimmed),
      builder: (context, snapshot) => builder(context, snapshot.data),
    );
  }
}

/// Аватар автора на Reels-экране с поддержкой реального фото и фолбэка.
class _ReelsAvatar extends StatelessWidget {
  const _ReelsAvatar({
    required this.photoUrl,
    required this.authorName,
    this.size = 44,
  });

  final String? photoUrl;
  final String authorName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final url = photoUrl?.trim() ?? '';
    final trimmedName = authorName.trim();
    final initial =
        trimmedName.isNotEmpty ? trimmedName.substring(0, 1).toUpperCase() : '';

    final fallback = Container(
      decoration: BoxDecoration(gradient: Z.artGradient(0)),
      alignment: Alignment.center,
      child: initial.isNotEmpty
          ? Text(
              initial,
              style: Z.text(size * 0.38, w: FontWeight.w800, color: Z.artInk),
            )
          : Icon(Icons.person_rounded, size: size * 0.5, color: Z.artInk),
    );

    final content = url.isEmpty
        ? fallback
        : CachedNetworkImage(
            imageUrl: url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, _) => fallback,
            errorWidget: (_, _, _) => fallback,
          );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(size * 0.28) : null,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.9),
          width: 1.8,
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), blurRadius: 12),
        ],
      ),
      child: vk
          ? ClipRRect(
              borderRadius: BorderRadius.circular((size * 0.28) - 1.5),
              child: content,
            )
          : ClipOval(child: content),
    );
  }
}

/// Нижний блок: живой автор с фото профиля, метаданные, описание, теги и музыка.
class _BottomInfo extends StatelessWidget {
  const _BottomInfo({
    required this.post,
    required this.viewsCount,
    required this.expanded,
    required this.musicPlaying,
    required this.onToggle,
    required this.onMusicTap,
  });

  final MomentPost post;
  final int viewsCount;
  final bool expanded;
  final bool musicPlaying;
  final VoidCallback onToggle;
  final VoidCallback onMusicTap;

  @override
  Widget build(BuildContext context) {
    final description = post.description.trim();
    const shadow = [Shadow(color: Color(0xB3000000), blurRadius: 10)];
    final date = post.uploadedTime == null
        ? null
        : DateFormat('dd.MM.yyyy · HH:mm').format(post.uploadedTime!.toLocal());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _AuthorStream(
          uid: post.userId,
          builder: (context, user) {
            final displayName = (user?.displayName.trim().isNotEmpty ?? false)
                ? user!.displayName.trim()
                : _authorOf(post);
            final handle = user?.handle.trim() ?? '';

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: post.userId.trim().isEmpty
                  ? null
                  : () => UserProfileScreen.open(context, uid: post.userId),
              child: Row(
                children: [
                  _ReelsAvatar(
                    photoUrl: user?.photoUrl,
                    authorName: displayName,
                    size: 44,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Z
                                    .text(
                                      15.5,
                                      w: FontWeight.w800,
                                      color: Colors.white,
                                    )
                                    .copyWith(shadows: shadow),
                              ),
                            ),
                            if (handle.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  handle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Z
                                      .text(
                                        12,
                                        w: FontWeight.w600,
                                        color: Colors.white70,
                                      )
                                      .copyWith(shadows: shadow),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        _MetaLine(viewsCount: viewsCount, date: date),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 10),
          _ExpandableDescription(
            text: description,
            expanded: expanded,
            onToggle: onToggle,
          ),
        ],
        if (post.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in post.tags)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(Z.isVk ? 8 : 999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    '#$tag',
                    style: Z.text(
                      11.5,
                      w: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (post.music != null && post.music!.title.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          _MusicPill(
            music: post.music!,
            playing: musicPlaying,
            onTap: onMusicTap,
          ),
        ],
      ],
    );
  }
}

/// Описание поста: кнопка «ещё / свернуть» появляется только при реальном
/// переполнении 2 строк.
class _ExpandableDescription extends StatelessWidget {
  const _ExpandableDescription({
    required this.text,
    required this.expanded,
    required this.onToggle,
  });

  final String text;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final style = Z
        .text(14, w: FontWeight.w500, color: Colors.white, height: 1.4)
        .copyWith(
          shadows: const [Shadow(color: Color(0xB3000000), blurRadius: 10)],
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: 2,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: overflows ? onToggle : null,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  maxLines: expanded ? 12 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
                if (overflows)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      expanded ? 'свернуть' : 'ещё',
                      style: Z.text(
                        12.5,
                        w: FontWeight.w700,
                        color: Colors.white70,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Фирменная стеклянная плашка играющего трека над/рядом с описанием.
class _MusicPill extends StatelessWidget {
  const _MusicPill({
    required this.music,
    required this.playing,
    required this.onTap,
  });

  final MomentMusic music;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = music.artist.trim().isNotEmpty
        ? '${music.artist.trim()} · ${music.title.trim()}'
        : music.title.trim();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Z.isVk ? 11 : 999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.36),
              borderRadius: BorderRadius.circular(Z.isVk ? 11 : 999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MusicWave(
                  size: 14,
                  bars: 3,
                  color: Colors.white,
                  animate: playing,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(
                      12,
                      w: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: Colors.white70,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Тонкая строка метаданных под именем автора: просмотры и дата.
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
        Z.hapticTap();
        _bounce.forward(from: 0);
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _scale,
        builder: (context, child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: Container(
          width: 50,
          height: 50,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.36),
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 14),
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
              Container(
                width: 19,
                height: 19,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  size: 11,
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

class _CoverNote extends StatelessWidget {
  const _CoverNote();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.music_note_rounded, size: 20, color: Colors.white),
    );
  }
}

/// Вертикальная стеклянная кнопка действия с пружинистым отскоком.
class _VerticalAction extends StatefulWidget {
  const _VerticalAction({
    required this.icon,
    required this.onTap,
    this.label,
    this.color = Colors.white,
    this.active = false,
    this.flip = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? label;
  final Color color;
  final bool active;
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
        end: 1.24,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.24,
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
      size: 24,
      color: widget.color,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Z.hapticImpact();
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
            _GlassControl(
              size: 46,
              tint: widget.active
                  ? const Color(0x3DFF2D55)
                  : Colors.black.withValues(alpha: 0.34),
              borderColor: widget.active
                  ? const Color(0x99FF2D55)
                  : Colors.white.withValues(alpha: 0.22),
              child: widget.flip ? Transform.flip(flipX: true, child: icon) : icon,
            ),
            if (widget.label != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  widget.label!,
                  style: Z
                      .text(12, w: FontWeight.w800, color: Colors.white)
                      .copyWith(
                        shadows: const [
                          Shadow(color: Color(0xB3000000), blurRadius: 8),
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

/// Полупрозрачная стеклянная кнопка: сквиркл в Lumen, круг в Zest.
class _GlassControl extends StatelessWidget {
  const _GlassControl({
    required this.child,
    this.size = 44,
    this.onTap,
    this.tint,
    this.borderColor,
  });

  final Widget child;
  final double size;
  final VoidCallback? onTap;
  final Color? tint;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final radius = vk ? BorderRadius.circular(size * 0.32) : BorderRadius.circular(999);

    final inner = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tint ?? Colors.black.withValues(alpha: 0.34),
            borderRadius: radius,
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.22),
            ),
          ),
          child: child,
        ),
      ),
    );

    if (onTap == null) return inner;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: inner,
    );
  }
}

/// Компактный стеклянный бейдж для верхней панели.
class _GlassBadge extends StatelessWidget {
  const _GlassBadge({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(Z.isVk ? 10 : 999);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.34),
            borderRadius: radius,
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: Colors.white),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: Z.text(12, w: FontWeight.w700, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Панель дополнительных действий поста (профиль, фото, текст, шаринг,
/// редактирование/удаление для владельца).
class _PostOptionsSheet extends StatelessWidget {
  const _PostOptionsSheet({
    required this.hasPhoto,
    required this.hasMusic,
    required this.hasAuthor,
    required this.isOwner,
  });

  final bool hasPhoto;
  final bool hasMusic;
  final bool hasAuthor;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final vk = Z.isVk;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, bottom > 0 ? 8 : 14),
        child: ZBlock(
          radius: vk ? 22 : 28,
          lip: vk ? 0 : 4,
          fill: Z.surface,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Z.ink3.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              if (hasAuthor)
                _OptionTile(
                  icon: Icons.person_outline_rounded,
                  tone: ZTone.primary,
                  label: 'Профиль автора',
                  onTap: () => Navigator.pop(context, 'author'),
                ),
              if (hasPhoto)
                _OptionTile(
                  icon: Icons.fullscreen_rounded,
                  tone: ZTone.tertiary,
                  label: 'Открыть фото на весь экран',
                  onTap: () => Navigator.pop(context, 'photo'),
                ),
              if (hasMusic)
                _OptionTile(
                  icon: Icons.lyrics_outlined,
                  tone: ZTone.secondary,
                  label: 'Текст песни',
                  onTap: () => Navigator.pop(context, 'lyrics'),
                ),
              _OptionTile(
                icon: Icons.ios_share_rounded,
                tone: ZTone.soft,
                label: 'Поделиться моментом',
                onTap: () => Navigator.pop(context, 'share'),
              ),
              if (isOwner) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: ZDash(),
                ),
                _OptionTile(
                  icon: Icons.edit_outlined,
                  tone: ZTone.primary,
                  label: 'Редактировать момент',
                  onTap: () => Navigator.pop(context, 'edit'),
                ),
                _OptionTile(
                  icon: Icons.delete_outline_rounded,
                  tone: ZTone.secondary,
                  label: 'Удалить момент',
                  danger: true,
                  onTap: () => Navigator.pop(context, 'delete'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.tone,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final ZTone tone;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Z.hapticTap();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            ZIconTile(icon: icon, tone: tone),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: Z.text(
                  14.5,
                  w: FontWeight.w700,
                  color: danger ? Z.danger : Z.ink,
                ),
              ),
            ),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}

/// Заблюренная панель комментариев: дерево веток, ввод и живые обновления.
class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({
    super.key,
    required this.post,
    required this.onCount,
    this.embedded = false,
  });

  final MomentPost post;

  /// Сообщает актуальное число комментариев — счётчик на экране обновляется.
  final ValueChanged<int> onCount;

  /// Встроенный режим: панель занимает всю высоту правой половины
  /// двухэкранного устройства вместо модального листа.
  final bool embedded;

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
          borderRadius: BorderRadius.circular(Z.isVk ? 18 : 24),
          side: BorderSide(
            color: Z.isVk ? Z.cardBorder : Z.outline,
            width: Z.isVk ? 1 : 2,
          ),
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
      ZSnackBar.error(context, 'Не удалось удалить: $e');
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
    final height = widget.embedded
        ? double.infinity
        : (screen * 0.78 - insets).clamp(260.0, screen);
    final vk = Z.isVk;
    final radius = Radius.circular(vk ? 22 : 28);

    return Padding(
      padding: EdgeInsets.only(bottom: widget.embedded ? 0 : insets),
      child: ClipRRect(
        borderRadius: widget.embedded
            ? BorderRadius.zero
            : BorderRadius.vertical(top: radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: Z.surface.withValues(alpha: 0.95),
              borderRadius: widget.embedded
                  ? BorderRadius.zero
                  : BorderRadius.vertical(top: radius),
              border: widget.embedded
                  ? null
                  : Border(
                      top: BorderSide(
                        color: vk ? Z.cardBorder : Z.outline,
                        width: vk ? 1 : 2,
                      ),
                    ),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                if (!widget.embedded)
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Z.ink3.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
                  child: Row(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.post.userId.trim().isEmpty
                            ? null
                            : () => UserProfileScreen.open(
                                context,
                                uid: widget.post.userId,
                              ),
                        child: ZUserAvatar(
                          uid: widget.post.userId,
                          size: 34,
                          tone: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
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
                      if (!widget.embedded)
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
    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Z.isVk ? 18 : 24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(Z.isVk ? 18 : 24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.broken_image_outlined,
                  size: 38,
                  color: Colors.white70,
                ),
                const SizedBox(height: 8),
                Text(
                  'Фото недоступно',
                  style: Z.text(13.5, w: FontWeight.w700, color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _authorOf(MomentPost post) {
  final name = post.authorName.trim();
  if (name.isNotEmpty) return name;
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
