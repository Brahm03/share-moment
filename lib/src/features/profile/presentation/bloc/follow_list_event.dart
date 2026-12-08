part of 'follow_list_bloc.dart';

sealed class FollowListEvent {
  const FollowListEvent();
}

final class FollowListStarted extends FollowListEvent {
  const FollowListStarted();
}

final class FollowListLoadMoreRequested extends FollowListEvent {
  const FollowListLoadMoreRequested();
}

final class FollowListUserFollowToggled extends FollowListEvent {
  const FollowListUserFollowToggled(this.uid);
  final String uid;
}

final class _FollowListExternalChanged extends FollowListEvent {
  const _FollowListExternalChanged(this.change);
  final FollowChangeEvent change;
}