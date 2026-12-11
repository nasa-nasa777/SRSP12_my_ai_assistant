/// Статус сообщения на экране.
enum MessageStatus { sent, sending, failed }

/// Одно сообщение в чате (от пользователя или от AI).
class ChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final DateTime time;
  final MessageStatus status;

  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.time,
    this.status = MessageStatus.sent,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      isUser: json['role'] == 'user',
      text: json['content'] as String? ?? '',
      time: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  ChatMessage copyWith({String? id, String? text, MessageStatus? status, DateTime? time}) {
    return ChatMessage(
      id: id ?? this.id,
      isUser: isUser,
      text: text ?? this.text,
      time: time ?? this.time,
      status: status ?? this.status,
    );
  }
}
