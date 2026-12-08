part of 'feed_bloc.dart';

enum FeedStatus { initial, loading, loaded, failure }

final class FeedState {
  const FeedState({
    this.status = FeedStatus.initial,
    this.tabIndex = 0,
    this.followingPosts = const [],
    this.discoverPosts = const [],
    this.posts = const [],
    this.errorMessage,
    this.pageError,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.suggestions = const {},
    this.refreshTick = 0,
  });

  final FeedStatus status;
  final int tabIndex;
  final List<MomentPost> followingPosts;
  final List<MomentPost> discoverPosts;
  final List<MomentPost> posts;
  final String? errorMessage;
  final String? pageError;
  final bool isLoadingMore;
  final bool hasMore;
  final Map<int, List<UserModel>> suggestions;

  /// Увеличивается по завершении мягкого обновления — по нему
  /// `RefreshIndicator` понимает, что загрузка закончилась.
  final int refreshTick;

  List<MomentPost> get activePosts =>
      tabIndex == 0 ? followingPosts : discoverPosts;

  FeedState copyWith({
    FeedStatus? status,
    int? tabIndex,
    List<MomentPost>? followingPosts,
    List<MomentPost>? discoverPosts,
    List<MomentPost>? posts,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? pageError,
    bool clearPageError = false,
    bool? isLoadingMore,
    bool? hasMore,
    Map<int, List<UserModel>>? suggestions,
    int? refreshTick,
  }) {
    return FeedState(
      status: status ?? this.status,
      tabIndex: tabIndex ?? this.tabIndex,
      followingPosts: followingPosts ?? this.followingPosts,
      discoverPosts: discoverPosts ?? this.discoverPosts,
      posts: posts ?? this.posts,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
      pageError: clearPageError ? null : pageError ?? this.pageError,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      suggestions: suggestions ?? this.suggestions,
      refreshTick: refreshTick ?? this.refreshTick,
    );
  }
}