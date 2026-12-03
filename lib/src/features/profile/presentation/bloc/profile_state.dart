part of 'profile_bloc.dart';

enum ProfileStatus { initial, loading, loaded, updating, failure }

final class ProfileState {
  const ProfileState({
    this.status = ProfileStatus.initial,
    this.data = const ProfileData(),
    this.errorMessage,
  });

  final ProfileStatus status;
  final ProfileData data;
  final String? errorMessage;

  ProfileState copyWith({
    ProfileStatus? status,
    ProfileData? data,
    String? errorMessage,
  }) {
    return ProfileState(
      status: status ?? this.status,
      data: data ?? this.data,
      errorMessage: errorMessage,
    );
  }
}