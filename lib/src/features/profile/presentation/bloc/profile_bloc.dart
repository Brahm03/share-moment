import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({
    required ProfileRepository profileRepository,
    required MomentRepository momentRepository,
  })  : _repository = profileRepository,
        _momentRepository = momentRepository,
        super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileCleared>(_onCleared);
    on<ProfileUpdated>(_onUpdated);
    on<ProfilePhotoUpdated>(_onPhotoUpdated);
    on<ProfileBannerUpdated>(_onBannerUpdated);
    on<ProfileBannerColorUpdated>(_onBannerColorUpdated);
    on<ProfileBannerCleared>(_onBannerCleared);
    on<ProfileStatusMusicUpdated>(_onStatusMusicUpdated);
    on<_ProfileStreamUpdated>(_onStreamUpdated);
    on<_ProfileMomentsUpdated>(_onMomentsUpdated);
    on<_ProfileStreamFailed>(_onStreamFailed);
  }

  final ProfileRepository _repository;
  final MomentRepository _momentRepository;
  StreamSubscription<ProfileData>? _profileSub;
  StreamSubscription<List<MomentPost>>? _momentsSub;

  Future<void> _onStarted(
    ProfileStarted event,
    Emitter<ProfileState> emit,
  ) async {
    final user = event.user ?? FirebaseAuth.instance.currentUser;
    if (user == null) {
      await _cancelSubscriptions();
      emit(const ProfileState());
      return;
    }

    emit(state.copyWith(status: ProfileStatus.loading));
    try {
      await _repository.syncUserToFirestore(user);

      await _cancelSubscriptions();
      _profileSub = _repository.watchProfile(user).listen(
        (data) => add(_ProfileStreamUpdated(data)),
        onError: (e) => add(_ProfileStreamFailed('Firestore error: $e')),
      );

      final uid = event.uid ?? user.uid;
      if (uid.isNotEmpty) {
        _momentsSub = _momentRepository
            .userMomentsStream(uid, includePrivate: true)
            .listen(
              (posts) => add(_ProfileMomentsUpdated(posts)),
              onError: (_) {},
            );
      }
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Profilni yuklashda xatolik: $e',
        ),
      );
    }
  }

  Future<void> _onCleared(
    ProfileCleared event,
    Emitter<ProfileState> emit,
  ) async {
    await _cancelSubscriptions();
    emit(const ProfileState());
  }

  void _onStreamUpdated(
    _ProfileStreamUpdated event,
    Emitter<ProfileState> emit,
  ) {
    final existingMoments = state.data.moments;
    final uploads = existingMoments.length > event.data.uploads
        ? existingMoments.length
        : event.data.uploads;

    emit(
      state.copyWith(
        status: ProfileStatus.loaded,
        data: event.data.copyWith(
          moments: existingMoments,
          uploads: uploads,
        ),
      ),
    );
  }

  void _onMomentsUpdated(
    _ProfileMomentsUpdated event,
    Emitter<ProfileState> emit,
  ) {
    final items = profileMomentsFromPosts(event.posts);
    emit(
      state.copyWith(
        status: ProfileStatus.loaded,
        data: state.data.copyWith(
          moments: items,
          uploads: items.length,
        ),
      ),
    );
  }

  void _onStreamFailed(_ProfileStreamFailed event, Emitter<ProfileState> emit) {
    emit(
      state.copyWith(
        status: ProfileStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  Future<void> _onUpdated(
    ProfileUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      await _repository.updateProfile(
        displayName: event.displayName,
        bio: event.bio,
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Failed to update profile: $e',
        ),
      );
    }
  }

  Future<void> _onPhotoUpdated(
    ProfilePhotoUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      await _repository.updatePhotoUrl(event.photoUrl);
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Не удалось сохранить фото: $e',
        ),
      );
    }
  }

  Future<void> _onBannerUpdated(
    ProfileBannerUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      await _repository.updateBannerUrl(event.bannerUrl);
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Не удалось сохранить обложку: $e',
        ),
      );
    }
  }

  Future<void> _onBannerColorUpdated(
    ProfileBannerColorUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      await _repository.updateBannerColor(event.bannerColor);
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Не удалось сохранить цвет обложки: $e',
        ),
      );
    }
  }

  Future<void> _onBannerCleared(
    ProfileBannerCleared event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      await _repository.clearBanner();
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Не удалось сбросить обложку: $e',
        ),
      );
    }
  }

  /// Сохраняет трек-статус профиля. Поток профиля (watchUser) сам подтянет
  /// новое значение, поэтому локально состояние не трогаем.
  Future<void> _onStatusMusicUpdated(
    ProfileStatusMusicUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      await _repository.updateStatusMusic(event.music);
    } catch (e) {
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Не удалось сохранить музыку статуса: $e',
        ),
      );
    }
  }

  Future<void> _cancelSubscriptions() async {
    await _profileSub?.cancel();
    await _momentsSub?.cancel();
    _profileSub = null;
    _momentsSub = null;
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    return super.close();
  }
}