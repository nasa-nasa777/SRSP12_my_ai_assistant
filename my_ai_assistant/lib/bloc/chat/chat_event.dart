/// События экрана чата (UI → Bloc).
sealed class ChatEvent {
  const ChatEvent();
}

/// Открыть чат: новый (id == null) или старый из истории.
class ChatOpened extends ChatEvent {
  final String? conversationId;
  const ChatOpened([this.conversationId]);
}

/// Пользователь отправил сообщение.
class ChatMessageSent extends ChatEvent {
  final String text;
  const ChatMessageSent(this.text);
}

/// Повторить неудачный запрос.
class ChatRetryRequested extends ChatEvent {
  final String messageId;
  const ChatRetryRequested(this.messageId);
}

/// Сменить роль AI-помощника.
class ChatRoleChanged extends ChatEvent {
  final String roleId;
  const ChatRoleChanged(this.roleId);
}

/// Вкл/выкл постепенный вывод ответа (Streaming).
class ChatStreamingToggled extends ChatEvent {
  final bool enabled;
  const ChatStreamingToggled(this.enabled);
}

/// Убрать плашку ошибки.
class ChatErrorDismissed extends ChatEvent {
  const ChatErrorDismissed();
}
