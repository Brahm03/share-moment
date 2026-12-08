part of 'follow_list_bloc.dart';

enum FollowListStatus { initial, loading, loaded, failure }

final class FollowListState {
  const FollowListState({
    this.status = FollowListStatus.initial,
    this.users = const [],
    this.followingUids = const {},
    this.pendingUids = const {},
    this.hasMore = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.actionError,
  });

  final FollowListStatus status;
  final List<UserModel> users;
  final Set<String> followingUids;
  final Set<String> pendingUids;
  final bool hasMore;
  final bool isLoadingMore;
  final String? errorMessage;
  final String? actionError;

  FollowListState copyWith({
    FollowListStatus? status,
    List<UserModel>? users,
    Set<String>? followingUids,
    Set<String>? pendingUids,
    bool? hasMore,
    bool? isLoadingMore,
    String? errorMessage,
    String? actionError,
    bool clearActionError = false,
  }) {
    return FollowListState(
      status: status ?? this.status,
      users: users ?? this.users,
      followingUids: followingUids ?? this.followingUids,
      pendingUids: pendingUids ?? this.pendingUids,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: errorMessage ?? this.errorMessage,
      actionError: clearActionError ? null : (actionError ?? this.actionError),
    );
  }
}