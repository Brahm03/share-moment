import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';

part 'feed_event.dart';
part 'feed_state.dart';

/// Лента в стиле Reels: подписывается на `overall` в Firestore.
class FeedBloc extends Bloc<FeedEvent, FeedState> {
  FeedBloc({required MomentRepository momentRepository})
      : _repository = momentRepository,
        super(const FeedState()) {
    on<FeedStarted>(_onStarted);
  }

  final MomentRepository _repository;

  Future<void> _onStarted(FeedStarted event, Emitter<FeedState> emit) async {
    emit(state.copyWith(status: FeedStatus.loading));
    await emit.forEach<List<MomentPost>>(
      _repository.reelsFeedStream(),
      onData: (posts) => state.copyWith(
        status: FeedStatus.loaded,
        posts: posts,
      ),
      onError: (error, _) => state.copyWith(
        status: FeedStatus.failure,
        errorMessage: error is FirebaseException &&
                error.code == 'permission-denied'
            ? 'Нет доступа к Firestore. Опубликуйте firestore.rules в проекте '
                'setlog-7554a.'
            : 'Ошибка загрузки ленты: $error',
      ),
    );
  }
}
