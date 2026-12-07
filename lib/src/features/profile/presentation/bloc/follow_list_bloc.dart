import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/features/profile/repository/follow_repository.dart';

part 'follow_list_event.dart';
part 'follow_list_state.dart';

class FollowListBloc extends Bloc<FollowListEvent, FollowListState> {
  FollowListBloc({
    required this.targetUid,
    required this.currentUid,
    required this.type,
    required FollowRepository followRepository,
  })  : _followRepository = followRepository,
        super(const FollowListState()) {
    on<FollowListStarted>(_onStarted);
    on<FollowListLoadMoreRequested>(_onLoadMore);
    on<FollowListUserFollowToggled>(_onUserFollowToggled);
    on<_FollowListExternalChanged>(_onExternalChanged);

    _changesSub = _followRepository.changes.listen(
      (change) => add(_FollowListExternalChanged(change)),
    );
  }

  final String targetUid;
  final String currentUid;
  final FollowListType type;
  final FollowRepository _followRepository;

  DocumentSnapshot? _lastDoc;
  StreamSubscription<FollowChangeEvent>? _changesSub;

  void _onExternalChanged(
    _FollowListExternalChanged event,
    Emitter<FollowListState> emit,
  ) {
    final uid = event.change.targetUid;
    if (state.pendingUids.contains(uid)) return;

    final Set<String> updated = Set<String>.from(state.followingUids);
    if (event.change.isFollowing) {
      updated.add(uid);
    } else {
      updated.remove(uid);
    }
    emit(state.copyWith(followingUids: updated));
  }

  Future<void> _onStarted(
    FollowListStarted event,
    Emitter<FollowListState> emit,
  ) async {
    emit(state.copyWith(status: FollowListStatus.loading));
    _lastDoc = null;

    try {
      final page = await _followRepository.fetchFollowList(
        targetUid: targetUid,
        type: type,
        currentUid: currentUid.isEmpty ? null : currentUid,
      );
      _lastDoc = page.lastDocument;

      emit(
        state.copyWith(
          status: FollowListStatus.loaded,
          users: page.users,
          followingUids: page.followingUids,
          hasMore: page.hasMore,
          isLoadingMore: false,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: FollowListStatus.failure,
          errorMessage: 'Ro‘yxatni yuklab bo‘lmadi: $e',
        ),
      );
    }
  }

  Future<void> _onLoadMore(
    FollowListLoadMoreRequested event,
    Emitter<FollowListState> emit,
  ) async {
    if (!state.hasMore || state.isLoadingMore || _lastDoc == null) return;

    emit(state.copyWith(isLoadingMore: true));
    try {
      final page = await _followRepository.fetchFollowList(
        targetUid: targetUid,
        type: type,
        currentUid: currentUid.isEmpty ? null : currentUid,
        startAfter: _lastDoc,
      );
      _lastDoc = page.lastDocument ?? _lastDoc;

      final Set<String> existingIds = state.users.map((u) => u.uid).toSet();
      final List<UserModel> mergedUsers = [
        ...state.users,
        for (final u in page.users)
          if (!existingIds.contains(u.uid)) u,
      ];

      emit(
        state.copyWith(
          users: mergedUsers,
          followingUids: {...state.followingUids, ...page.followingUids},
          hasMore: page.hasMore,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onUserFollowToggled(
    FollowListUserFollowToggled event,
    Emitter<FollowListState> emit,
  ) async {
    final uid = event.uid;
    if (currentUid.isEmpty ||
        uid.isEmpty ||
        uid == currentUid ||
        state.pendingUids.contains(uid)) {
      return;
    }

    final wasFollowing = state.followingUids.contains(uid);
    final Set<String> optimisticFollowing =
        Set<String>.from(state.followingUids);
    if (wasFollowing) {
      optimisticFollowing.remove(uid);
    } else {
      optimisticFollowing.add(uid);
    }

    emit(
      state.copyWith(
        followingUids: optimisticFollowing,
        pendingUids: {...state.pendingUids, uid},
        clearActionError: true,
      ),
    );

    try {
      final confirmed = await _followRepository.toggleFollow(
        currentUid: currentUid,
        targetUid: uid,
      );
      final Set<String> finalFollowing = Set<String>.from(state.followingUids);
      if (confirmed) {
        finalFollowing.add(uid);
      } else {
        finalFollowing.remove(uid);
      }
      final Set<String> nextPending = Set<String>.from(state.pendingUids)
        ..remove(uid);
      emit(
        state.copyWith(
          followingUids: finalFollowing,
          pendingUids: nextPending,
        ),
      );
    } catch (e) {
      final Set<String> revertedFollowing =
          Set<String>.from(state.followingUids);
      if (wasFollowing) {
        revertedFollowing.add(uid);
      } else {
        revertedFollowing.remove(uid);
      }
      final Set<String> nextPending = Set<String>.from(state.pendingUids)
        ..remove(uid);
      emit(
        state.copyWith(
          followingUids: revertedFollowing,
          pendingUids: nextPending,
          actionError: 'Amalni bajarib bo‘lmadi: $e',
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _changesSub?.cancel();
    return super.close();
  }
}