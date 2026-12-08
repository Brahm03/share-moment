part of 'feed_bloc.dart';

sealed class FeedEvent {
  const FeedEvent();
}

final class FeedStarted extends FeedEvent {
  const FeedStarted({this.currentUid = ''});
  final String currentUid;
}

final class FeedTabChanged extends FeedEvent {
  const FeedTabChanged(this.tabIndex);
  final int tabIndex;
}