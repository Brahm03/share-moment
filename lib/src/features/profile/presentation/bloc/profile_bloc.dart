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
    on<ProfileStarted>(_onStarted);
    on<ProfileUpdated>(_onUpdated);
  }

  final ProfileRepository _repository;
  final MomentRepository _momentRepository;

  Future<void> _onStarted(
    ProfileStarted event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.loading));
    try {
      final data = await _repository.loadProfile();
      emit(state.copyWith(status: ProfileStatus.loaded, data: data));
    } catch (e) {
      emit(state.copyWith(
        status: ProfileStatus.failure,
        errorMessage: 'Profilni yuklashda xatolik: $e',
      ));
      return;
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

  Future<void> _onUpdated(
    ProfileUpdated event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(status: ProfileStatus.updating));
    try {
      final data = await _repository.updateProfile(
        displayName: event.displayName,
        bio: event.bio,
      );
      emit(state.copyWith(status: ProfileStatus.loaded, data: data));
    } catch (e) {
      emit(state.copyWith(
        status: ProfileStatus.failure,
        errorMessage: 'Profilni yangilashda xatolik: $e',
      ));
    }
  }
}
