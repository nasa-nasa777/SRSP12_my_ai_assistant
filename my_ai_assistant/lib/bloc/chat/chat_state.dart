import '../../models/chat_message.dart';

/// Состояния интерфейса из задания (Модуль 4):
/// empty — экран без сообщений, loading — ждём ответ,
/// success — ответ получен, error — ошибка сервера,
/// offline — нет интернета, timeout — превышено время ожидания.
enum ChatStatus { empty, loading, success, error, offline, timeout }

class ChatState {
  final List<ChatMessage> messages;
  final String? conversationId;
  final String role;
  final ChatStatus status;
  final String? errorMessage;

  /// true, пока ждём ответ — повторная отправка запрещена.
  final bool isSending;

  /// true, пока загружаем старый диалог из истории.
  final bool isLoadingHistory;
  final bool streamingEnabled;

  const ChatState({
    this.messages = const [],
    this.conversationId,
    this.role = 'assistant',
    this.status = ChatStatus.empty,
    this.errorMessage,
    this.isSending = false,
    this.isLoadingHistory = false,
    this.streamingEnabled = true,
  });

  bool get hasError =>
      status == ChatStatus.error ||
      status == ChatStatus.offline ||
      status == ChatStatus.timeout;

  ChatState copyWith({
    List<ChatMessage>? messages,
    String? conversationId,
    String? role,
    ChatStatus? status,
    String? errorMessage,
    bool clearError = false,
    bool? isSending,
    bool? isLoadingHistory,
    bool? streamingEnabled,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      conversationId: conversationId ?? this.conversationId,
      role: role ?? this.role,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isSending: isSending ?? this.isSending,
      isLoadingHistory: isLoadingHistory ?? this.isLoadingHistory,
      streamingEnabled: streamingEnabled ?? this.streamingEnabled,
    );
  }
}
