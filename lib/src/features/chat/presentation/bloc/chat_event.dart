part of 'chat_bloc.dart';

sealed class ChatEvent {
  const ChatEvent();
}

/// Запустить наблюдение за диалогами текущего пользователя.
final class ChatStarted extends ChatEvent {
  const ChatStarted();
}

/// Остановить наблюдение (например, при выходе из аккаунта).
final class ChatCleared extends ChatEvent {
  const ChatCleared();
}

final class _ChatUpdated extends ChatEvent {
  const _ChatUpdated(this.conversations);
  final List<ChatConversation> conversations;
}

final class _ChatFailed extends ChatEvent {
  const _ChatFailed(this.message);
  final String message;
}
