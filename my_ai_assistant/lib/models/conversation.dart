import 'chat_message.dart';

/// Диалог из истории.
class Conversation {
  final String id;
  final String title;
  final String role;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int messageCount;
  final String lastMessage;
  final List<ChatMessage> messages;

  const Conversation({
    required this.id,
    required this.title,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
    this.messageCount = 0,
    this.lastMessage = '',
    this.messages = const [],
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    DateTime parse(dynamic v) =>
        DateTime.tryParse(v as String? ?? '')?.toLocal() ?? DateTime.now();
    final rawMessages = json['messages'] as List<dynamic>? ?? const [];
    final messages = rawMessages
        .map((m) => ChatMessage.fromJson(m as Map<String, dynamic>))
        .toList();
    return Conversation(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Новый чат',
      role: json['role'] as String? ?? 'assistant',
      createdAt: parse(json['createdAt']),
      updatedAt: parse(json['updatedAt']),
      messageCount: json['messageCount'] as int? ?? messages.length,
      lastMessage: json['lastMessage'] as String? ?? '',
      messages: messages,
    );
  }
}
