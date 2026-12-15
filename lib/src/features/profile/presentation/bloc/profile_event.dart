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

/// Новый URL аватара уже загружен в хранилище — сохраняем его в профиль.
final class ProfilePhotoUpdated extends ProfileEvent {
  const ProfilePhotoUpdated({required this.photoUrl});

  final String photoUrl;
}

/// Новый URL обложки (баннера) уже загружен в хранилище — сохраняем его.
final class ProfileBannerUpdated extends ProfileEvent {
  const ProfileBannerUpdated({required this.bannerUrl});

  final String bannerUrl;
}

/// Пользователь выбрал цвет обложки (без фото) — сохраняем его.
final class ProfileBannerColorUpdated extends ProfileEvent {
  const ProfileBannerColorUpdated({required this.bannerColor});

  /// Цвет в формате `#RRGGBB`.
  final String bannerColor;
}

/// Сброс обложки к фирменному виду (без фото и без кастомного цвета).
final class ProfileBannerCleared extends ProfileEvent {
  const ProfileBannerCleared();
}

/// Пользователь выбрал трек-статус профиля. `null` — убрать музыку.
final class ProfileStatusMusicUpdated extends ProfileEvent {
  const ProfileStatusMusicUpdated(this.music);

  final MomentMusic? music;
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