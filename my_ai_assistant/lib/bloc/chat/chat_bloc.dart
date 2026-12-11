import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/api_service.dart';
import '../../models/chat_message.dart';
import 'chat_event.dart';
import 'chat_state.dart';

/// BLoC чата: UI → Event → ChatBloc → State → UI.
/// Вся логика отправки, стриминга и обработки ошибок — здесь, а не в виджетах.
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  ChatBloc(this._api)
      : super(ChatState(streamingEnabled: _api.streamingEnabled)) {
    on<ChatOpened>(_onOpened);
    on<ChatMessageSent>((event, emit) => _send(event.text, emit));
    on<ChatRetryRequested>(_onRetry);
    on<ChatRoleChanged>(_onRoleChanged);
    on<ChatStreamingToggled>(_onStreamingToggled);
    on<ChatErrorDismissed>(
      (event, emit) => emit(state.copyWith(
        clearError: true,
        status: state.messages.isEmpty ? ChatStatus.empty : ChatStatus.success,
      )),
    );
  }

  final ApiService _api;
  int _localId = 0;
  String? _currentStreamId;

  String _newLocalId() => 'local_${DateTime.now().microsecondsSinceEpoch}_${_localId++}';

  // ---------- Открыть новый или старый чат ----------
  Future<void> _onOpened(ChatOpened event, Emitter<ChatState> emit) async {
    final id = event.conversationId;
    if (id == null) {
      emit(ChatState(role: state.role, streamingEnabled: state.streamingEnabled));
      return;
    }
    emit(ChatState(
      conversationId: id,
      role: state.role,
      streamingEnabled: state.streamingEnabled,
      status: ChatStatus.loading,
      isLoadingHistory: true,
    ));
    try {
      final conv = await _api.getConversation(id);
      emit(state.copyWith(
        messages: conv.messages,
        role: conv.role,
        isLoadingHistory: false,
        status: conv.messages.isEmpty ? ChatStatus.empty : ChatStatus.success,
        clearError: true,
      ));
    } on ApiException catch (e) {
      emit(state.copyWith(
        isLoadingHistory: false,
        status: _statusFor(e),
        errorMessage: e.message,
      ));
    }
  }

  // ---------- Отправка сообщения ----------
  Future<void> _send(String rawText, Emitter<ChatState> emit) async {
    final text = rawText.trim();
    // Запрет повторной отправки во время обработки запроса.
    if (text.isEmpty || state.isSending) return;

    final userMsg = ChatMessage(
      id: _newLocalId(),
      isUser: true,
      text: text,
      time: DateTime.now(),
      status: MessageStatus.sending,
    );
    emit(state.copyWith(
      messages: [...state.messages, userMsg],
      isSending: true,
      status: ChatStatus.loading,
      clearError: true,
    ));

    try {
      if (state.streamingEnabled) {
        await _sendStreaming(userMsg, emit);
      } else {
        final reply = await _api.sendMessage(
          message: text,
          conversationId: state.conversationId,
          role: state.role,
        );
        final aiMsg = ChatMessage(
          id: _newLocalId(),
          isUser: false,
          text: reply.reply,
          time: reply.time,
        );
        emit(state.copyWith(
          messages: [..._markSent(userMsg.id), aiMsg],
          conversationId: reply.conversationId,
          isSending: false,
          status: ChatStatus.success,
        ));
      }
    } on ApiException catch (e) {
      // Сообщение не теряется: остаётся в списке со статусом failed и кнопкой «Повторить».
      // Недописанный ответ AI убираем, сообщение пользователя оставляем.
      final partialId = _currentStreamId;
      _currentStreamId = null;
      final kept = state.messages
          .where((m) => m.id != partialId)
          .map((m) => m.id == userMsg.id ? m.copyWith(status: MessageStatus.failed) : m)
          .toList();
      emit(state.copyWith(
        messages: kept,
        isSending: false,
        status: _statusFor(e),
        errorMessage: e.message,
      ));
    }
  }

  Future<void> _sendStreaming(ChatMessage userMsg, Emitter<ChatState> emit) async {
    final aiId = 'stream_${_newLocalId()}';
    _currentStreamId = aiId;
    var buffer = '';
    var conversationId = state.conversationId;

    await for (final ev in _api.streamMessage(
      message: userMsg.text,
      conversationId: state.conversationId,
      role: state.role,
    )) {
      conversationId = ev.conversationId ?? conversationId;
      if (ev.type == 'delta') {
        buffer += ev.text;
      } else if (ev.type == 'done') {
        buffer = ev.text.isNotEmpty ? ev.text : buffer;
      } else {
        continue;
      }
      final aiMsg = ChatMessage(id: aiId, isUser: false, text: buffer, time: DateTime.now());
      final withoutAi = _markSent(userMsg.id).where((m) => m.id != aiId).toList();
      emit(state.copyWith(
        messages: [...withoutAi, aiMsg],
        conversationId: conversationId,
        // пока идёт поток — запрос ещё обрабатывается
        isSending: ev.type != 'done',
        status: ev.type == 'done' ? ChatStatus.success : ChatStatus.loading,
      ));
    }
    _currentStreamId = null;
    if (state.isSending) {
      // поток закончился без события done
      emit(state.copyWith(isSending: false, status: ChatStatus.success));
    }
  }

  List<ChatMessage> _markSent(String id) => state.messages
      .map((m) => m.id == id ? m.copyWith(status: MessageStatus.sent) : m)
      .toList();

  // ---------- Повтор неудачного запроса ----------
  Future<void> _onRetry(ChatRetryRequested event, Emitter<ChatState> emit) async {
    if (state.isSending) return;
    final failed = state.messages.where((m) => m.id == event.messageId).toList();
    if (failed.isEmpty) return;
    emit(state.copyWith(
      messages: state.messages.where((m) => m.id != event.messageId).toList(),
    ));
    await _send(failed.first.text, emit);
  }

  void _onRoleChanged(ChatRoleChanged event, Emitter<ChatState> emit) {
    emit(state.copyWith(role: event.roleId));
  }

  Future<void> _onStreamingToggled(
      ChatStreamingToggled event, Emitter<ChatState> emit) async {
    await _api.saveStreaming(event.enabled);
    emit(state.copyWith(streamingEnabled: event.enabled));
  }

  ChatStatus _statusFor(ApiException e) {
    switch (e.type) {
      case ApiErrorType.offline:
        return ChatStatus.offline;
      case ApiErrorType.timeout:
        return ChatStatus.timeout;
      default:
        return ChatStatus.error;
    }
  }
}
