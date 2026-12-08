part of 'user_profile_bloc.dart';

enum UserProfileStatus { initial, loading, loaded, notFound, failure }

final class UserProfileState {
  const UserProfileState({
    this.status = UserProfileStatus.initial,
    this.user,
    this.moments = const [],
    this.isOwnProfile = false,
    this.isFollowing = false,
    this.isFollowActionLoading = false,
    this.optimisticFollowersDelta = 0,
    this.errorMessage,
    this.actionError,
  });

  final UserProfileStatus status;
  final UserModel? user;
  final List<ProfileMomentItem> moments;
  final bool isOwnProfile;
  final bool isFollowing;
  final bool isFollowActionLoading;
  final int optimisticFollowersDelta;
  final String? errorMessage;
  final String? actionError;

  int get displayFollowersCount {
    final base = user?.followersCount ?? 0;
    final adjusted = base + optimisticFollowersDelta;
    return adjusted < 0 ? 0 : adjusted;
  }

  int get displayFollowingCount => user?.followingCount ?? 0;

  int get displayUploadsCount {
    final saved = user?.momentsCount ?? 0;
    return moments.length > saved ? moments.length : saved;
  }

  UserProfileState copyWith({
    UserProfileStatus? status,
    UserModel? user,
    List<ProfileMomentItem>? moments,
    bool? isOwnProfile,
    bool? isFollowing,
    bool? isFollowActionLoading,
    int? optimisticFollowersDelta,
    String? errorMessage,
    String? actionError,
    bool clearActionError = false,
  }) {
    return UserProfileState(
      status: status ?? this.status,
      user: user ?? this.user,
      moments: moments ?? this.moments,
      isOwnProfile: isOwnProfile ?? this.isOwnProfile,
      isFollowing: isFollowing ?? this.isFollowing,
      isFollowActionLoading:
          isFollowActionLoading ?? this.isFollowActionLoading,
      optimisticFollowersDelta:
          optimisticFollowersDelta ?? this.optimisticFollowersDelta,
      errorMessage: errorMessage ?? this.errorMessage,
      actionError: clearActionError ? null : (actionError ?? this.actionError),
    );
  }
}