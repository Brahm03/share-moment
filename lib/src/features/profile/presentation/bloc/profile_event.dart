part of 'profile_bloc.dart';

sealed class ProfileEvent {
  const ProfileEvent();
}

final class ProfileStarted extends ProfileEvent {
  const ProfileStarted();
}

final class ProfileUpdated extends ProfileEvent {
  const ProfileUpdated({
    required this.displayName,
    required this.bio,
  });

  final String displayName;
  final String bio;
}