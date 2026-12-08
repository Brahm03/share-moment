import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';

part 'feed_event.dart';
part 'feed_state.dart';

class FeedBloc extends Bloc<FeedEvent, FeedState> {
  FeedBloc({required MomentRepository momentRepository})
      : _repository = momentRepository,
        super(const FeedState()) {
    on<FeedStarted>(_onStarted);
    on<FeedTabChanged>(_onTabChanged);
    on<_FeedDiscoverUpdated>(_onDiscoverUpdated);
    on<_FeedFollowingUpdated>(_onFollowingUpdated);
    on<_FeedFailed>(_onFailed);
  }

  final MomentRepository _repository;
  StreamSubscription<List<MomentPost>>? _discoverSub;
  StreamSubscription<List<MomentPost>>? _followingSub;

  Future<void> _onStarted(FeedStarted event, Emitter<FeedState> emit) async {
    emit(state.copyWith(status: FeedStatus.loading));
    await _cancelSubscriptions();

    _discoverSub = _repository.reelsFeedStream().listen(
      (posts) => add(_FeedDiscoverUpdated(posts)),
      onError: (error) => add(_FeedFailed(error)),
    );

    if (event.currentUid.isNotEmpty) {
      _followingSub = _repository.followingFeedStream(event.currentUid).listen(
        (posts) => add(_FeedFollowingUpdated(posts)),
        onError: (error) => add(_FeedFailed(error)),
      );
    }
  }

  void _onTabChanged(FeedTabChanged event, Emitter<FeedState> emit) {
    emit(state.copyWith(tabIndex: event.tabIndex));
  }

  void _onDiscoverUpdated(
    _FeedDiscoverUpdated event,
    Emitter<FeedState> emit,
  ) {
    emit(
      state.copyWith(
        status: FeedStatus.loaded,
        discoverPosts: event.posts,
      ),
    );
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
    final error = event.error;
    emit(
      state.copyWith(
        status: FeedStatus.failure,
        errorMessage: error is FirebaseException &&
                error.code == 'permission-denied'
            ? 'Нет доступа к Firestore. Опубликуйте firestore.rules в проекте '
                'setlog-7554a.'
            : 'Ошибка загрузки ленты: $error',
      ),
    );
  }

  Future<void> _cancelSubscriptions() async {
    await _discoverSub?.cancel();
    await _followingSub?.cancel();
    _discoverSub = null;
    _followingSub = null;
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    return super.close();
  }
}

final class _FeedDiscoverUpdated extends FeedEvent {
  const _FeedDiscoverUpdated(this.posts);
  final List<MomentPost> posts;
}

final class _FeedFollowingUpdated extends FeedEvent {
  const _FeedFollowingUpdated(this.posts);
  final List<MomentPost> posts;
}

final class _FeedFailed extends FeedEvent {
  const _FeedFailed(this.error);
  final Object error;
}