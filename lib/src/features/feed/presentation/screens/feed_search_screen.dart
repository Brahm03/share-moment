import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/formate_time.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/screens/user_profile_screen.dart';

import '../../../../../widgets/shimmer_box.dart';
import '../../../../../widgets/zest_shimmer.dart';
import '../../../../../widgets/zest_widgets.dart';
import '../../../moment_view/presentation/screens/moment_post_detail_screen.dart';

/// Полноэкранный поиск в стиле Instagram/TikTok: строка поиска сверху, а под
/// ней — таббар с вкладками «Все», «Публикации», «Люди», «Хештеги» и «Музыка».
class FeedSearchScreen extends StatefulWidget {
  const FeedSearchScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FeedSearchScreen()));
  }

  @override
  State<FeedSearchScreen> createState() => _FeedSearchScreenState();
}

class _FeedSearchScreenState extends State<FeedSearchScreen> {
  static const int _postsLimit = 100;

  final TextEditingController _search = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final UserFirestoreService _users = UserFirestoreService();

  StreamSubscription<List<MomentPost>>? _sub;
  Timer? _debounce;

  List<MomentPost> _posts = const [];
  List<MomentPost> _postResults = const [];
  List<UserModel> _people = const [];
  List<_TagHit> _tagHits = const [];
  List<_MusicHit> _musicHits = const [];
  List<UserModel> _suggested = const [];
  List<_TagHit> _trending = const [];

  String _query = '';
  int _tab = 0;
  int _peopleRequest = 0;
  bool _loadingPosts = true;
  bool _searchingPeople = false;

  bool get _hasQuery => _query.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _subscribePosts();
    _loadSuggested();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sub?.cancel();
    _search.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _subscribePosts() {
    final repository = context.read<MomentRepository>();
    _sub?.cancel();
    _sub = repository
        .reelsFeedStream(limit: _postsLimit)
        .listen(
          (posts) {
            if (!mounted) return;
            setState(() {
              _posts = posts;
              _loadingPosts = false;
              _trending = _trendingTags(posts);
              _recompute();
            });
          },
          onError: (_) {
            if (!mounted) return;
            setState(() => _loadingPosts = false);
          },
        );
  }

  Future<void> _loadSuggested() async {
    try {
      final users = await _users.randomSuggestedUsers(
        excludeUids: <String>{},
        limit: 8,
      );
      if (!mounted) return;
      setState(() => _suggested = users);
    } catch (_) {
      // Подсказки вторичны — экран поиска работает и без них.
    }
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _recompute();
      _tab = 0;
      _searchingPeople = value.trim().isNotEmpty;
    });
    _debounce?.cancel();
    final term = value.trim();
    if (term.isEmpty) {
      _peopleRequest++;
      setState(() {
        _people = const [];
        _searchingPeople = false;
      });
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 320),
      () => _runPeopleSearch(term),
    );
  }

  Future<void> _runPeopleSearch(String term) async {
    final request = ++_peopleRequest;
    try {
      final results = await _users.searchUsers(term);
      if (!mounted || request != _peopleRequest) return;
      setState(() {
        _people = results;
        _searchingPeople = false;
      });
    } catch (_) {
      if (!mounted || request != _peopleRequest) return;
      setState(() {
        _people = const [];
        _searchingPeople = false;
      });
    }
  }

  void _recompute() {
    final raw = _query.trim().toLowerCase();
    if (raw.isEmpty) {
      _postResults = const [];
      _tagHits = const [];
      _musicHits = const [];
      return;
    }
    final needle = raw.replaceAll('#', '');
    _postResults = _posts.where((post) {
      if (post.description.toLowerCase().contains(raw)) return true;
      if (post.authorName.toLowerCase().contains(raw)) return true;
      if (needle.isNotEmpty &&
          post.tags.any((t) => t.toLowerCase().contains(needle))) {
        return true;
      }
      final music = post.music;
      if (music != null) {
        if (music.title.toLowerCase().contains(raw)) return true;
        if (music.artist.toLowerCase().contains(raw)) return true;
      }
      return false;
    }).toList();

    _tagHits = needle.isEmpty
        ? const []
        : _aggregateTags(_posts)
              .where((hit) => hit.tag.toLowerCase().contains(needle))
              .toList();

    _musicHits = raw.isEmpty
        ? const []
        : _aggregateMusic(_posts)
              .where(
                (hit) =>
                    hit.music.title.toLowerCase().contains(raw) ||
                    hit.music.artist.toLowerCase().contains(raw),
              )
              .toList();
  }

  List<_TagHit> _trendingTags(List<MomentPost> posts) =>
      _aggregateTags(posts).take(12).toList(growable: false);

  List<_TagHit> _aggregateTags(List<MomentPost> posts) {
    final counts = <String, String>{};
    final order = <String>[];
    for (final post in posts) {
      for (final tag in post.tags) {
        final key = tag.toLowerCase();
        if (!counts.containsKey(key)) {
          counts[key] = tag;
          order.add(key);
        }
      }
    }
    final result = <_TagHit>[
      for (final key in order)
        _TagHit(
          tag: counts[key]!,
          count: posts
              .where((p) => p.tags.any((t) => t.toLowerCase() == key))
              .length,
        ),
    ];
    result.sort((a, b) => b.count.compareTo(a.count));
    return result;
  }

  List<_MusicHit> _aggregateMusic(List<MomentPost> posts) {
    final byId = <String, MomentMusic>{};
    final counts = <String, int>{};
    for (final post in posts) {
      final music = post.music;
      if (music == null || music.id.isEmpty) continue;
      byId[music.id] = music;
      counts[music.id] = (counts[music.id] ?? 0) + 1;
    }
    final result = <_MusicHit>[
      for (final id in byId.keys)
        _MusicHit(music: byId[id]!, count: counts[id]!),
    ];
    result.sort((a, b) => b.count.compareTo(a.count));
    return result;
  }

  void _clearQuery() {
    _search.clear();
    _debounce?.cancel();
    _peopleRequest++;
    setState(() {
      _query = '';
      _people = const [];
      _searchingPeople = false;
      _recompute();
    });
  }

  void _selectTag(String tag) {
    final text = '#$tag';
    _search.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _focus.unfocus();
    setState(() {
      _query = text;
      _tab = 1;
      _recompute();
    });
  }

  void _selectMusic(MomentMusic music) {
    _search.value = TextEditingValue(
      text: music.title,
      selection: TextSelection.collapsed(offset: music.title.length),
    );
    _focus.unfocus();
    setState(() {
      _query = music.title;
      _tab = 1;
      _recompute();
    });
  }

  void _openAuthor(String uid) {
    if (uid.trim().isEmpty) return;
    UserProfileScreen.open(context, uid: uid);
  }

  void _openPost(List<MomentPost> posts, int index) {
    if (posts.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MomentPostDetailScreen(posts: posts, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.canvas,
      // В скине VK системная зона сверху не резервируется: строка поиска сама
      // получает отступ под статус-бар (см. padding ниже).
      body: ZSafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                8,
                8 +
                    (Z.skin == AppSkin.vk
                        ? MediaQuery.paddingOf(context).top
                        : 0),
                16,
                2,
              ),
              child: Row(
                children: [
                  ZIconButton(
                    icon: Icons.arrow_back,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ZSearch(
                      hint: 'Люди, публикации, #хештеги, музыка',
                      controller: _search,
                      onChanged: _onQueryChanged,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                  if (_hasQuery) ...[
                    const SizedBox(width: 6),
                    ZIconButton(
                      icon: Icons.close_rounded,
                      size: 36,
                      iconSize: 18,
                      onTap: _clearQuery,
                    ),
                  ],
                ],
              ),
            ),
            if (_hasQuery) _tabBar(),
            const SizedBox(height: 6),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _tabBar() {
    final tabs = <(String, int?)>[
      ('Все', null),
      ('Публикации', _postResults.length),
      ('Люди', _people.length),
      ('Хештеги', _tagHits.length),
      ('Музыка', _musicHits.length),
    ];
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: tabs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => _SearchTabPill(
          label: tabs[i].$1,
          count: tabs[i].$2,
          on: i == _tab,
          onTap: () => setState(() => _tab = i),
        ),
      ),
    );
  }

  Widget _body() {
    if (!_hasQuery) return _discoverBody();
    if (_loadingPosts && _posts.isEmpty) {
      return const ZListSkeleton(
        rows: 5,
        showButton: false,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
      );
    }
    switch (_tab) {
      case 0:
        return _allResults();
      case 1:
        return _postsResults();
      case 2:
        return _peopleResults();
      case 3:
        return _tagResults();
      case 4:
        return _musicResults();
      default:
        return _allResults();
    }
  }

  Widget _discoverBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (_trending.isNotEmpty) ...[
          const _SectionHeader(
            icon: Icons.tag_rounded,
            title: 'Популярные хештеги',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hit in _trending)
                _TagPill(tag: hit.tag, onTap: () => _selectTag(hit.tag)),
            ],
          ),
          const SizedBox(height: 22),
        ],
        if (_suggested.isNotEmpty) ...[
          const _SectionHeader(
            icon: Icons.auto_awesome_rounded,
            title: 'Кого посмотреть',
          ),
          const SizedBox(height: 6),
          for (final user in _suggested)
            _PersonTile(user: user, onTap: () => _openAuthor(user.uid)),
        ],
        if (_trending.isEmpty && _suggested.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: _EmptySearchState(
              icon: Icons.search_rounded,
              title: 'Что ищем?',
              subtitle:
                  'Введите имя, ник, #хештег или название трека — покажем '
                  'публикации, людей, хештеги и музыку.',
            ),
          ),
      ],
    );
  }

  Widget _allResults() {
    final hasAny =
        _postResults.isNotEmpty ||
        _people.isNotEmpty ||
        _tagHits.isNotEmpty ||
        _musicHits.isNotEmpty ||
        _searchingPeople;
    if (!hasAny) return _nothingFound();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (_people.isNotEmpty) ...[
          _SectionHeader(
            icon: Icons.people_alt_rounded,
            title: 'Люди',
            trailing: '${_people.length}',
            onTap: () => setState(() => _tab = 2),
          ),
          const SizedBox(height: 6),
          for (final user in _people.take(3))
            _PersonTile(user: user, onTap: () => _openAuthor(user.uid)),
          const SizedBox(height: 20),
        ],
        if (_tagHits.isNotEmpty) ...[
          _SectionHeader(
            icon: Icons.tag_rounded,
            title: 'Хештеги',
            trailing: '${_tagHits.length}',
            onTap: () => setState(() => _tab = 3),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final hit in _tagHits.take(8))
                _TagPill(
                  tag: hit.tag,
                  count: hit.count,
                  onTap: () => _selectTag(hit.tag),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
        if (_musicHits.isNotEmpty) ...[
          _SectionHeader(
            icon: Icons.music_note_rounded,
            title: 'Музыка',
            trailing: '${_musicHits.length}',
            onTap: () => setState(() => _tab = 4),
          ),
          const SizedBox(height: 6),
          for (final hit in _musicHits.take(3))
            _TrackTile(hit: hit, onTap: () => _selectMusic(hit.music)),
          const SizedBox(height: 20),
        ],
        if (_postResults.isNotEmpty) ...[
          _SectionHeader(
            icon: Icons.grid_view_rounded,
            title: 'Публикации',
            trailing: '${_postResults.length}',
            onTap: () => setState(() => _tab = 1),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _postResults.take(6).length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _PostResultCard(
                post: _postResults[i],
                onTap: () => _openPost(_postResults, i),
              ),
            ),
        ],
      ],
    );
  }

  Widget _postsResults() {
    if (_postResults.isEmpty) return _nothingFound();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _postResults.length,
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _PostResultCard(
          post: _postResults[i],
          onTap: () => _openPost(_postResults, i),
        ),
      ),
    );
  }

  Widget _peopleResults() {
    if (_searchingPeople && _people.isEmpty) {
      return const ZListSkeleton(
        rows: 5,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
      );
    }
    if (_people.isEmpty) return _nothingFound();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _people.length,
      itemBuilder: (_, i) => _PersonTile(
        user: _people[i],
        onTap: () => _openAuthor(_people[i].uid),
      ),
    );
  }

  Widget _tagResults() {
    if (_tagHits.isEmpty) return _nothingFound();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _tagHits.length,
      itemBuilder: (_, i) => _HashtagTile(
        hit: _tagHits[i],
        onTap: () => _selectTag(_tagHits[i].tag),
      ),
    );
  }

  Widget _musicResults() {
    if (_musicHits.isEmpty) return _nothingFound();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _musicHits.length,
      itemBuilder: (_, i) => _TrackTile(
        hit: _musicHits[i],
        onTap: () => _selectMusic(_musicHits[i].music),
      ),
    );
  }

  Widget _nothingFound() {
    return const Padding(
      padding: EdgeInsets.only(top: 60),
      child: _EmptySearchState(
        icon: Icons.search_off_rounded,
        title: 'Ничего не найдено',
        subtitle: 'Попробуйте другое имя, ник, #хештег или название трека.',
      ),
    );
  }
}

class _TagHit {
  const _TagHit({required this.tag, required this.count});

  final String tag;
  final int count;
}

class _MusicHit {
  const _MusicHit({required this.music, required this.count});

  final MomentMusic music;
  final int count;
}

/// Пилл-вкладка таббара с опциональным счётчиком.
class _SearchTabPill extends StatelessWidget {
  const _SearchTabPill({
    required this.label,
    required this.count,
    required this.on,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inner = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Z.text(
              13.5,
              w: FontWeight.w800,
              color: on ? Z.onInverse : Z.ink3,
            ),
          ),
          if (count != null && count! > 0) ...[
            const SizedBox(width: 7),
            ZBadge(
              '$count',
              fill: on ? Colors.white.withValues(alpha: 0.22) : Z.primarySoft,
              color: on ? Z.onInverse : Z.onPrimarySoft,
            ),
          ],
        ],
      ),
    );
    return GestureDetector(
      onTap: onTap,
      child: on
          ? ZBlock(
              radius: 999,
              lip: 3,
              fill: Z.inverse,
              child: SizedBox(height: 40, child: Center(child: inner)),
            )
          : SizedBox(height: 40, child: Center(child: inner)),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Z.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: Z.onPrimarySoft),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: Z.display(17))),
          if (trailing != null)
            Text(
              trailing!,
              style: Z.text(11.5, w: FontWeight.w800, color: Z.ink3),
            ),
          if (onTap != null) const ZChevron(),
        ],
      ),
    );
  }
}

/// Человек: аватар, имя, ник и переход в детальный профиль.
class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.user, required this.onTap});

  final UserModel user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = user.displayName.trim().isEmpty
        ? 'Setlog Creator'
        : user.displayName.trim();
    final handle = user.handle.trim().isEmpty ? '@setlog' : user.handle.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: ZBlock(
        radius: 20,
        lip: 2,
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(
          children: [
            _SearchAvatar(name: name, photoUrl: user.photoUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$handle · ${_fmt(user.followersCount)} подписчиков',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}

class _SearchAvatar extends StatelessWidget {
  const _SearchAvatar({required this.name, required this.photoUrl});

  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Z.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: Z.outline, width: 2),
      ),
      child: ClipOval(
        child: url.isEmpty
            ? _initials(initials)
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) => const ShimmerBox(radius: 999),
                errorWidget: (_, _, _) => _initials(initials),
              ),
      ),
    );
  }

  Widget _initials(String initials) => ColoredBox(
    color: Z.primarySoft,
    child: Center(
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: Z.text(15, w: FontWeight.w800, color: Z.onPrimarySoft),
      ),
    ),
  );
}

/// Результат-публикация: превью слева, описание и автор справа.
class _PostResultCard extends StatelessWidget {
  const _PostResultCard({required this.post, required this.onTap});

  final MomentPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = post.description.trim().isNotEmpty
        ? post.description.trim()
        : 'Публикация';
    final author = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : 'Setlog';
    return ZBlock(
      radius: 20,
      lip: 2,
      padding: const EdgeInsets.all(8),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 76,
              height: 76,
              child: post.fileUrl.isEmpty
                  ? ColoredBox(color: Z.surface2)
                  : CachedNetworkImage(
                      imageUrl: post.fileUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const ShimmerBox(radius: 0),
                      errorWidget: (_, _, _) => ColoredBox(
                        color: Z.surface2,
                        child: Icon(Icons.broken_image_outlined, color: Z.ink3),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Z.text(13.5, w: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.person_outline_rounded, size: 13, color: Z.ink3),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Z.text(11.5, w: FontWeight.w600, color: Z.ink2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _StaticStat(
                      icon: Icons.favorite_border_rounded,
                      value: post.likesCount,
                    ),
                    const SizedBox(width: 12),
                    _StaticStat(
                      icon: Icons.mode_comment_outlined,
                      value: post.commentsCount,
                    ),
                    const SizedBox(width: 12),
                    _StaticStat(
                      icon: Icons.visibility_outlined,
                      value: post.viewsCount,
                    ),
                    if (post.uploadedTime != null) ...[
                      const Spacer(),
                      Text(
                        context.formatRelativeTime(
                          post.uploadedTime!,
                          now: DateTime.now(),
                        ),
                        style: Z.text(10.5, w: FontWeight.w600, color: Z.ink3),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StaticStat extends StatelessWidget {
  const _StaticStat({required this.icon, required this.value});

  final IconData icon;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Z.ink3),
        const SizedBox(width: 4),
        Text(
          _fmt(value),
          style: Z.text(11.5, w: FontWeight.w700, color: Z.ink3),
        ),
      ],
    );
  }
}

/// Хештег-результат: тег и количество публикаций с ним.
class _HashtagTile extends StatelessWidget {
  const _HashtagTile({required this.hit, required this.onTap});

  final _TagHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: ZBlock(
        radius: 20,
        lip: 2,
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Z.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '#',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Z.onPrimarySoft,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${hit.tag}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${hit.count} ${_plural(hit.count)}',
                    style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                  ),
                ],
              ),
            ),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}

/// Трек-результат: обложка, название и исполнитель.
class _TrackTile extends StatelessWidget {
  const _TrackTile({required this.hit, required this.onTap});

  final _MusicHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final music = hit.music;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: ZBlock(
        radius: 20,
        lip: 2,
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 48,
                height: 48,
                child: (music.coverUrl ?? '').isEmpty
                    ? DecoratedBox(
                        decoration: BoxDecoration(gradient: Z.artGradient(3)),
                        child: Icon(Icons.music_note_rounded, color: Z.artInk),
                      )
                    : CachedNetworkImage(
                        imageUrl: music.coverUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => const ShimmerBox(radius: 0),
                        errorWidget: (_, _, _) => ColoredBox(
                          color: Z.surface2,
                          child: Icon(Icons.music_note_rounded, color: Z.ink3),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    music.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(14, w: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${music.artist} · ${hit.count} ${_plural(hit.count)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                  ),
                ],
              ),
            ),
            const ZChevron(),
          ],
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.tag, this.count, required this.onTap});

  final String tag;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Z.primarySoft,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Z.outline, width: 1.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '#$tag',
              style: Z.text(12.5, w: FontWeight.w800, color: Z.onPrimarySoft),
            ),
            if (count != null && count! > 0) ...[
              const SizedBox(width: 6),
              Text(
                '$count',
                style: Z.text(11, w: FontWeight.w800, color: Z.ink3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.92 + 0.08 * value, child: child),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Z.primarySoft,
              shape: BoxShape.circle,
              border: Border.all(color: Z.outline, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Z.outline,
                  offset: Offset(0, 3),
                  blurRadius: 0,
                ),
              ],
            ),
            child: Icon(icon, size: 34, color: Z.onPrimarySoft),
          ),
          const SizedBox(height: 16),
          Text(title, style: Z.display(20)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Z.text(12.5, color: Z.ink2, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

String _fmt(int value) {
  if (value < 1000) return '$value';
  if (value < 1000000) {
    final k = value / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
  }
  final m = value / 1000000;
  return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
}

String _plural(int value) {
  final mod10 = value % 10;
  final mod100 = value % 100;
  if (mod10 == 1 && mod100 != 11) return 'публикация';
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) {
    return 'публикации';
  }
  return 'публикаций';
}
