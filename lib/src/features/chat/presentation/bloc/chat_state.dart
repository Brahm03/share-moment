part of 'chat_bloc.dart';

enum ChatStatus { initial, loading, loaded, failure }

final class ChatState {
  const ChatState({
    this.status = ChatStatus.initial,
    this.conversations = const [],
    this.errorMessage,
  });

  final ChatStatus status;
  final List<ChatConversation> conversations;
  final String? errorMessage;

  ChatState copyWith({
    ChatStatus? status,
    List<ChatConversation>? conversations,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ChatState(
      status: status ?? this.status,
      conversations: conversations ?? this.conversations,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
