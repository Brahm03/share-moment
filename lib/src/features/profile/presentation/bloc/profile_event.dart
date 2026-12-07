part of 'profile_bloc.dart';

sealed class ProfileEvent {
  const ProfileEvent();
}

final class ProfileStarted extends ProfileEvent {
  const ProfileStarted({this.uid, this.user});

  final String? uid;
  final User? user;
}

final class ProfileCleared extends ProfileEvent {
  const ProfileCleared();
}

final class ProfileUpdated extends ProfileEvent {
  const ProfileUpdated({
    required this.displayName,
    required this.bio,
  });

  final String displayName;
  final String bio;
}

final class _ProfileStreamUpdated extends ProfileEvent {
  const _ProfileStreamUpdated(this.data);
  final ProfileData data;
}

final class _ProfileMomentsUpdated extends ProfileEvent {
  const _ProfileMomentsUpdated(this.posts);
  final List<MomentPost> posts;
}

final class _ProfileStreamFailed extends ProfileEvent {
  const _ProfileStreamFailed(this.message);
  final String message;
}