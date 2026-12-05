part of 'profile_bloc.dart';

sealed class ProfileEvent {
  const ProfileEvent();
}

final class ProfileStarted extends ProfileEvent {
  const ProfileStarted({this.uid});

  /// Uid текущего пользователя — нужен для стрима `users/{uid}/moments`.
  final String? uid;
  const ProfileStarted({this.user});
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

final class _ProfileStreamFailed extends ProfileEvent {
  const _ProfileStreamFailed(this.message);
  final String message;
}