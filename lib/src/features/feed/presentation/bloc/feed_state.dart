part of 'feed_bloc.dart';

enum FeedStatus { initial, loading, loaded, failure }

final class FeedState {
  const FeedState({
    this.status = FeedStatus.initial,
    this.posts = const [],
    this.errorMessage,
  });

  final FeedStatus status;
  final List<MomentPost> posts;
  final String? errorMessage;

  FeedState copyWith({
    FeedStatus? status,
    List<MomentPost>? posts,
    String? errorMessage,
  }) {
    return FeedState(
      status: status ?? this.status,
      posts: posts ?? this.posts,
      errorMessage: errorMessage,
    );
  }
}
