part of 'feed_bloc.dart';

sealed class FeedEvent {
  const FeedEvent();
}

final class FeedStarted extends FeedEvent {
  const FeedStarted();
}
