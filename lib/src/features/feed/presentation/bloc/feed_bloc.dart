import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';

part 'feed_event.dart';
part 'feed_state.dart';

/// Постраничная загрузка ленты `overall` (Discover) и живой поток `Following`.
class FeedBloc extends Bloc<FeedEvent, FeedState> {
  FeedBloc({
    required MomentRepository momentRepository,
    required UserFirestoreService userFirestoreService,
    String? currentUserId,
  })  : _repository = momentRepository,
        _users = userFirestoreService,
        _providedUserId = currentUserId,
        super(const FeedState()) {
    on<FeedStarted>(_onStarted);
    on<FeedTabChanged>(_onTabChanged);
    on<_FeedFollowingUpdated>(_onFollowingUpdated);
    on<_FeedFailed>(_onFailed);
    on<FeedRefreshed>(_onRefreshed);
    on<FeedNextPageRequested>(_onNextPageRequested);
  }

  static const int pageSize = 10;

  final MomentRepository _repository;
  final UserFirestoreService _users;
  final String? _providedUserId;

  StreamSubscription<List<MomentPost>>? _followingSub;

  MomentFeedCursor? _cursor;
  int _generation = 0;
  bool _hasMore = true;
  bool _isFetchingPage = false;

  String get _currentUserId =>
      _providedUserId ?? FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _onStarted(FeedStarted event, Emitter<FeedState> emit) async {
    final generation = ++_generation;
    _cursor = null;
    _hasMore = true;
    _isFetchingPage = false;

    emit(
      state.copyWith(
        status: FeedStatus.loading,
        posts: const [],
        discoverPosts: const [],
        suggestions: const {},
        isLoadingMore: false,
        hasMore: true,
        clearErrorMessage: true,
        clearPageError: true,
      ),
    );

    await _cancelSubscriptions();

    final uid = event.currentUid.isNotEmpty ? event.currentUid : _currentUserId;

    if (uid.isNotEmpty) {
      _followingSub = _repository.followingFeedStream(uid).listen(
        (posts) => add(_FeedFollowingUpdated(posts)),
        onError: (error) => add(_FeedFailed(error)),
      );
    }

    try {
      final page = await _repository.reelsFeedPage(limit: pageSize);
      if (generation != _generation) return;
      _cursor = page.cursor;
      _hasMore = page.hasMore;
      final suggestions = await _suggestionsForFirstPage(generation);
      if (generation != _generation) return;
      emit(
        state.copyWith(
          status: FeedStatus.loaded,
          posts: page.posts,
          discoverPosts: page.posts,
          suggestions: suggestions.isEmpty
              ? const {}
              : {page.posts.length: suggestions},
          hasMore: _hasMore,
          clearErrorMessage: true,
          clearPageError: true,
        ),
      );
    } catch (error) {
      if (generation != _generation) return;
      emit(
        state.copyWith(
          status: FeedStatus.failure,
          errorMessage: _formatErrorMessage(error),
          hasMore: false,
          clearPageError: true,
        ),
      );
    }
  }

  void _onTabChanged(FeedTabChanged event, Emitter<FeedState> emit) {
    emit(state.copyWith(tabIndex: event.tabIndex, clearPageError: true));
  }

  void _onFollowingUpdated(
    _FeedFollowingUpdated event,
    Emitter<FeedState> emit,
  ) {
    emit(
      state.copyWith(
        status: FeedStatus.loaded,
        followingPosts: event.posts,
      ),
    );
  }

  void _onFailed(_FeedFailed event, Emitter<FeedState> emit) {
    emit(
      state.copyWith(
        status: FeedStatus.failure,
        errorMessage: _formatErrorMessage(event.error),
      ),
    );
  }

  String _formatErrorMessage(Object error) {
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'Нет доступа к Firestore. Опубликуйте firestore.rules в проекте '
          'setlog-7554a.';
    }
    return 'Ошибка загрузки ленты: $error';
  }

  Future<void> _onRefreshed(
    FeedRefreshed event,
    Emitter<FeedState> emit,
  ) async {
    final generation = ++_generation;
    _isFetchingPage = false;
    try {
      final page = await _repository.reelsFeedPage(limit: pageSize);
      if (generation != _generation) return;
      _cursor = page.cursor;
      _hasMore = page.hasMore;
      final suggestions = await _suggestionsForFirstPage(generation);
      if (generation != _generation) return;
      emit(
        state.copyWith(
          status: FeedStatus.loaded,
          posts: page.posts,
          discoverPosts: page.posts,
          suggestions: suggestions.isEmpty
              ? const {}
              : {page.posts.length: suggestions},
          hasMore: _hasMore,
          isLoadingMore: false,
          refreshTick: state.refreshTick + 1,
          clearErrorMessage: true,
          clearPageError: true,
        ),
      );
    } catch (_) {
      if (generation != _generation) return;
      emit(
        state.copyWith(
          refreshTick: state.refreshTick + 1,
          pageError:
              'Не удалось обновить ленту. Потяните вниз, чтобы повторить.',
        ),
      );
    }
  }

  Future<void> _onNextPageRequested(
    FeedNextPageRequested event,
    Emitter<FeedState> emit,
  ) async {
    // Пагинация относится только к Discover (Following — живой поток).
    if (state.tabIndex == 0 ||
        _isFetchingPage ||
        !_hasMore ||
        state.status != FeedStatus.loaded) {
      return;
    }

    final generation = _generation;
    _isFetchingPage = true;
    emit(state.copyWith(isLoadingMore: true, clearPageError: true));
    try {
      final page = await _repository.reelsFeedPage(
        cursor: _cursor,
        limit: pageSize,
      );
      if (generation != _generation) return;
      _cursor = page.cursor;
      _hasMore = page.hasMore;

      final existingIds = state.discoverPosts.map((p) => p.id).toSet();
      final nextPosts = [
        ...state.discoverPosts,
        for (final p in page.posts)
          if (!existingIds.contains(p.id)) p,
      ];

      emit(
        state.copyWith(
          posts: nextPosts,
          discoverPosts: nextPosts,
          hasMore: _hasMore,
          isLoadingMore: false,
          clearPageError: true,
        ),
      );
    } catch (_) {
      if (generation != _generation) return;
      emit(
        state.copyWith(
          isLoadingMore: false,
          pageError:
              'Не удалось загрузить следующие моменты. Нажмите, чтобы повторить.',
        ),
      );
    } finally {
      if (generation == _generation) _isFetchingPage = false;
    }
  }

  Future<List<UserModel>> _suggestionsForFirstPage(int generation) async {
    try {
      final users = await _users.randomSuggestedUsers(
        excludeUids: {if (_currentUserId.isNotEmpty) _currentUserId},
      );
      return generation == _generation ? users : const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _cancelSubscriptions() async {
    await _followingSub?.cancel();
    _followingSub = null;
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    return super.close();
  }
}

final class _FeedFollowingUpdated extends FeedEvent {
  const _FeedFollowingUpdated(this.posts);
  final List<MomentPost> posts;
}

final class _FeedFailed extends FeedEvent {
  const _FeedFailed(this.error);
  final Object error;
}
