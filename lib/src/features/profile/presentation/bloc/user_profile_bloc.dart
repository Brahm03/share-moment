import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';

part 'user_profile_event.dart';
part 'user_profile_state.dart';

class UserProfileBloc extends Bloc<UserProfileEvent, UserProfileState> {
  UserProfileBloc({
    required this.targetUid,
    required this.currentUid,
    required UserFirestoreService userFirestoreService,
    required MomentRepository momentRepository,
    required FollowRepository followRepository,
  })  : _userService = userFirestoreService,
        _momentRepository = momentRepository,
        _followRepository = followRepository,
        super(
          UserProfileState(
            isOwnProfile: currentUid.isNotEmpty && currentUid == targetUid,
          ),
        ) {
    on<UserProfileStarted>(_onStarted);
    on<UserProfileFollowToggled>(_onFollowToggled);
    on<_UserProfileUserUpdated>(_onUserUpdated);
    on<_UserProfileMomentsUpdated>(_onMomentsUpdated);
    on<_UserProfileFollowStatusUpdated>(_onFollowStatusUpdated);
    on<_UserProfileCanViewPrivateUpdated>(_onCanViewPrivateUpdated);
    on<_UserProfileFailed>(_onFailed);
  }

  final String targetUid;
  final String currentUid;
  final UserFirestoreService _userService;
  final MomentRepository _momentRepository;
  final FollowRepository _followRepository;

  StreamSubscription<UserModel?>? _userSub;
  StreamSubscription<List<MomentPost>>? _momentsSub;
  StreamSubscription<bool>? _followSub;
  StreamSubscription<bool>? _canViewPrivateSub;

  Future<void> _onStarted(
    UserProfileStarted event,
    Emitter<UserProfileState> emit,
  ) async {
    await _cancelSubscriptions();

    if (targetUid.isEmpty) {
      emit(state.copyWith(status: UserProfileStatus.notFound));
      return;
    }

    emit(state.copyWith(status: UserProfileStatus.loading));

    _userSub = _userService.watchUser(targetUid).listen(
      (user) => add(_UserProfileUserUpdated(user)),
      onError: (e) => add(_UserProfileFailed('Profilni yuklashda xatolik: $e')),
    );

    _bindMomentsStream(includePrivate: state.isOwnProfile);

    if (!state.isOwnProfile && currentUid.isNotEmpty) {
      _followSub = _followRepository
          .watchIsFollowing(currentUid: currentUid, targetUid: targetUid)
          .listen(
            (following) => add(_UserProfileFollowStatusUpdated(following)),
          );

      _canViewPrivateSub = _followRepository
          .watchCanViewPrivateMoments(
            currentUid: currentUid,
            targetUid: targetUid,
          )
          .listen(
            (canView) => add(_UserProfileCanViewPrivateUpdated(canView)),
          );
    }
  }

  void _bindMomentsStream({required bool includePrivate}) {
    _momentsSub?.cancel();
    _momentsSub = _momentRepository
        .userMomentsStream(targetUid, includePrivate: includePrivate)
        .listen(
          (posts) => add(_UserProfileMomentsUpdated(posts)),
          onError: (_) {},
        );
  }

  void _onCanViewPrivateUpdated(
    _UserProfileCanViewPrivateUpdated event,
    Emitter<UserProfileState> emit,
  ) {
    final includePrivate = state.isOwnProfile || event.canView;
    _bindMomentsStream(includePrivate: includePrivate);
  }

  void _onUserUpdated(
    _UserProfileUserUpdated event,
    Emitter<UserProfileState> emit,
  ) {
    final user = event.user;
    if (user == null) {
      emit(state.copyWith(status: UserProfileStatus.notFound));
      return;
    }

    final nextDelta =
        state.isFollowActionLoading &&
            user.followersCount != state.user?.followersCount
        ? 0
        : state.optimisticFollowersDelta;

    emit(
      state.copyWith(
        status: UserProfileStatus.loaded,
        user: user,
        optimisticFollowersDelta: nextDelta,
      ),
    );
  }

  void _onMomentsUpdated(
    _UserProfileMomentsUpdated event,
    Emitter<UserProfileState> emit,
  ) {
    emit(state.copyWith(moments: profileMomentsFromPosts(event.posts)));
  }

  void _onFollowStatusUpdated(
    _UserProfileFollowStatusUpdated event,
    Emitter<UserProfileState> emit,
  ) {
    if (!state.isFollowActionLoading) {
      emit(state.copyWith(isFollowing: event.isFollowing));
    }
  }

  void _onFailed(
    _UserProfileFailed event,
    Emitter<UserProfileState> emit,
  ) {
    emit(
      state.copyWith(
        status: UserProfileStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  Future<void> _onFollowToggled(
    UserProfileFollowToggled event,
    Emitter<UserProfileState> emit,
  ) async {
    if (state.isOwnProfile ||
        state.isFollowActionLoading ||
        currentUid.isEmpty ||
        targetUid.isEmpty) {
      return;
    }

    final previous = state.isFollowing;
    final next = !previous;

    emit(
      state.copyWith(
        isFollowing: next,
        isFollowActionLoading: true,
        optimisticFollowersDelta: next ? 1 : -1,
        clearActionError: true,
      ),
    );

    try {
      final confirmed = await _followRepository.toggleFollow(
        currentUid: currentUid,
        targetUid: targetUid,
      );
      emit(
        state.copyWith(
          isFollowing: confirmed,
          isFollowActionLoading: false,
          optimisticFollowersDelta: 0,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isFollowing: previous,
          isFollowActionLoading: false,
          optimisticFollowersDelta: 0,
          actionError: 'Amalni bajarib bo‘lmadi: $e',
        ),
      );
    }
  }

  Future<void> _cancelSubscriptions() async {
    await _userSub?.cancel();
    await _momentsSub?.cancel();
    await _followSub?.cancel();
    await _canViewPrivateSub?.cancel();
    _userSub = null;
    _momentsSub = null;
    _followSub = null;
    _canViewPrivateSub = null;
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    return super.close();
  }
}