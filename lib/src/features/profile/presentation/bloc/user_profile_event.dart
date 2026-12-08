part of 'user_profile_bloc.dart';

sealed class UserProfileEvent {
  const UserProfileEvent();
}

final class UserProfileStarted extends UserProfileEvent {
  const UserProfileStarted();
}

final class UserProfileFollowToggled extends UserProfileEvent {
  const UserProfileFollowToggled();
}

final class _UserProfileUserUpdated extends UserProfileEvent {
  const _UserProfileUserUpdated(this.user);
  final UserModel? user;
}

final class _UserProfileMomentsUpdated extends UserProfileEvent {
  const _UserProfileMomentsUpdated(this.posts);
  final List<MomentPost> posts;
}

final class _UserProfileFollowStatusUpdated extends UserProfileEvent {
  const _UserProfileFollowStatusUpdated(this.isFollowing);
  final bool isFollowing;
}

final class _UserProfileCanViewPrivateUpdated extends UserProfileEvent {
  const _UserProfileCanViewPrivateUpdated(this.canView);
  final bool canView;
}

final class _UserProfileFailed extends UserProfileEvent {
  const _UserProfileFailed(this.message);
  final String message;
}