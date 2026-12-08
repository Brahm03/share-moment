part of 'feed_bloc.dart';

enum FeedStatus { initial, loading, loaded, failure }

final class FeedState {
  const FeedState({
    this.status = FeedStatus.initial,
    this.tabIndex = 0,
    this.followingPosts = const [],
    this.discoverPosts = const [],
    this.errorMessage,
  });

  final FeedStatus status;
  final int tabIndex;
  final List<MomentPost> followingPosts;
  final List<MomentPost> discoverPosts;
  final String? errorMessage;

  List<MomentPost> get activePosts =>
      tabIndex == 0 ? followingPosts : discoverPosts;

  FeedState copyWith({
    FeedStatus? status,
    int? tabIndex,
    List<MomentPost>? followingPosts,
    List<MomentPost>? discoverPosts,
    String? errorMessage,
  }) {
    return FeedState(
      status: status ?? this.status,
      tabIndex: tabIndex ?? this.tabIndex,
      followingPosts: followingPosts ?? this.followingPosts,
      discoverPosts: discoverPosts ?? this.discoverPosts,
      errorMessage: errorMessage,
    );
  }
}