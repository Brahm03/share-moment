import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/chat/repository/chat_repository.dart';

part 'chat_event.dart';
part 'chat_state.dart';

/// Список диалогов текущего пользователя. Держит живой поток из Firestore,
/// поэтому новый чат или входящее сообщение появляются в списке сами.
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  ChatBloc({required ChatRepository repository})
    : _repository = repository,
      super(const ChatState()) {
    on<ChatStarted>(_onStarted);
    on<ChatCleared>(_onCleared);
    on<_ChatUpdated>(_onUpdated);
    on<_ChatFailed>(_onFailed);
  }

  final ChatRepository _repository;
  StreamSubscription<List<ChatConversation>>? _subscription;

  Future<void> _onStarted(ChatStarted event, Emitter<ChatState> emit) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      await _reset(emit);
      return;
    }

    emit(state.copyWith(status: ChatStatus.loading));
    await _subscription?.cancel();
    _subscription = _repository
        .watchConversations(uid)
        .listen(
          (items) => add(_ChatUpdated(items)),
          onError: (e) => add(_ChatFailed('Failed to load chats: $e')),
        );
  }

  Future<void> _onCleared(ChatCleared event, Emitter<ChatState> emit) async {
    await _reset(emit);
  }

  Future<void> _reset(Emitter<ChatState> emit) async {
    await _subscription?.cancel();
    _subscription = null;
    emit(const ChatState());
  }

  void _onUpdated(_ChatUpdated event, Emitter<ChatState> emit) {
    emit(
      state.copyWith(
        status: ChatStatus.loaded,
        conversations: event.conversations,
        clearError: true,
      ),
    );
  }

  void _onFailed(_ChatFailed event, Emitter<ChatState> emit) {
    emit(
      state.copyWith(
        status: ChatStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
