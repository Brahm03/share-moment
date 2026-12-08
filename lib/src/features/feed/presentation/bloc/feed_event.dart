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
/// Мягкое обновление: перезагружает первую страницу, не скрывая текущие
/// посты (используется для pull-to-refresh и тапа по активной вкладке).
final class FeedRefreshed extends FeedEvent {
  const FeedRefreshed();
}

final class FeedNextPageRequested extends FeedEvent {
  const FeedNextPageRequested();
}
