import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';

part 'feed_event.dart';
part 'feed_state.dart';

/// Постраничная загрузка ленты `overall` и подбор авторов для рекомендаций.
class FeedBloc extends Bloc<FeedEvent, FeedState> {
  FeedBloc({
    required MomentRepository momentRepository,
    required UserFirestoreService userFirestoreService,
    String? currentUserId,
  }) : _repository = momentRepository,
       _users = userFirestoreService,
       _providedUserId = currentUserId,
       super(const FeedState()) {
    on<FeedStarted>(_onStarted);
    on<FeedRefreshed>(_onRefreshed);
    on<FeedNextPageRequested>(_onNextPageRequested);
  }

  static const int pageSize = 10;

  final MomentRepository _repository;
  final UserFirestoreService _users;
  final String? _providedUserId;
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
        suggestions: const {},
        isLoadingMore: false,
        hasMore: true,
        clearErrorMessage: true,
        clearPageError: true,
      ),
    );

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
          errorMessage: 'Ошибка загрузки ленты: $error',
          hasMore: false,
          clearPageError: true,
        ),
      );
    }
  }

  Future<void> _onRefreshed(
    FeedRefreshed event,
    Emitter<FeedState> emit,
  ) async {
    final generation = ++_generation;
    try {
      final page = await _repository.reelsFeedPage(limit: pageSize);
      if (generation != _generation) return;
      _cursor = page.cursor;
      _hasMore = page.hasMore;
      _isFetchingPage = false;
      final suggestions = await _suggestionsForFirstPage(generation);
      if (generation != _generation) return;
      emit(
        state.copyWith(
          status: FeedStatus.loaded,
          posts: page.posts,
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
      // Посты оставляем на экране — просто сообщаем, что обновить не вышло.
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
    if (_isFetchingPage || !_hasMore || state.status != FeedStatus.loaded) {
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
      final posts = [...state.posts, ...page.posts];

      emit(
        state.copyWith(
          posts: posts,
          hasMore: _hasMore,
          isLoadingMore: false,
          clearPageError: true,
        ),
      );
    } catch (error) {
      if (generation != _generation) return;
      emit(
        state.copyWith(
          isLoadingMore: false,
          pageError: 'Не удалось загрузить следующие моменты. Нажмите, чтобы повторить.',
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
}
