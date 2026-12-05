import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
  ProfileBloc({required ProfileRepository profileRepository})
    : _repository = profileRepository,
      super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileCleared>(_onCleared);
    on<ProfileUpdated>(_onUpdated);
    on<_ProfileStreamUpdated>(_onStreamUpdated);
    on<_ProfileStreamFailed>(_onStreamFailed);
  }

  final ProfileRepository _repository;
  final MomentRepository _momentRepository;
  StreamSubscription<ProfileData>? _profileSub;

  Future<void> _onStarted(
    ProfileStarted event,
    Emitter<ProfileState> emit,
  ) async {
    final user = event.user ?? FirebaseAuth.instance.currentUser;
    if (user == null) {
      await _profileSub?.cancel();
      _profileSub = null;
      emit(const ProfileState());
      return;
    }

    emit(state.copyWith(status: ProfileStatus.loading));
    try {
      // 1. Auth user'ni Firestore'ga yozish / tekshirish
      await _repository.syncUserToFirestore(user);

      // 2. Oldingi stream'ni yopib, real-time snapshots'ga ulanish
      await _profileSub?.cancel();
      _profileSub = _repository
          .watchProfile(user)
          .listen(
            (data) => add(_ProfileStreamUpdated(data)),
            onError: (e) => add(_ProfileStreamFailed('Firestore error: $e')),
          );
    } catch (e) {
      emit(state.copyWith(
        status: ProfileStatus.failure,
        errorMessage: 'Profilni yuklashda xatolik: $e',
      ));
      return;
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          errorMessage: 'Failed to load profile: $e',
        ),
      );
    }

    final uid = event.uid;
    if (uid == null || uid.isEmpty) return;

    // Личные моменты из `users/{uid}/moments` — стрим обновляет сетку в профиле.
    await emit.forEach<List<MomentPost>>(
      _momentRepository.userMomentsStream(uid),
      onData: (posts) => state.copyWith(
        status: ProfileStatus.loaded,
        data: state.data.copyWith(moments: profileMomentsFromPosts(posts)),
      ),
      onError: (_, _) => state,
    );
  }

  Future<void> _onCleared(
    ProfileCleared event,
    Emitter<ProfileState> emit,
  ) async {
    await _profileSub?.cancel();
    _profileSub = null;
    emit(const ProfileState());
  }

  void _onStreamUpdated(
    _ProfileStreamUpdated event,
    Emitter<ProfileState> emit,
  ) {
    emit(state.copyWith(status: ProfileStatus.loaded, data: event.data));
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
      // Firestore yangilanganda snapshots() o'zi UI'ga yangi datani olib keladi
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

  @override
  Future<void> close() async {
    await _profileSub?.cancel();
    return super.close();
  }
}
