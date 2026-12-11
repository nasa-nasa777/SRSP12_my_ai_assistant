import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:my_ai_assistant/data/api_service.dart';
import 'package:my_ai_assistant/main.dart';
import 'package:my_ai_assistant/models/chat_message.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // ---------- Unit-тесты ----------
  test('ChatMessage.fromJson различает пользователя и AI', () {
    final user = ChatMessage.fromJson(
        {'id': '1', 'role': 'user', 'content': 'Привет', 'createdAt': '2026-12-10T10:00:00Z'});
    final ai = ChatMessage.fromJson(
        {'id': '2', 'role': 'assistant', 'content': 'Здравствуйте', 'createdAt': '2026-12-10T10:00:01Z'});
    expect(user.isUser, isTrue);
    expect(ai.isUser, isFalse);
    expect(ai.text, 'Здравствуйте');
  });

  test('ApiService отправляет POST /api/chat и читает ответ', () async {
    final client = MockClient((req) async {
      expect(req.url.path, '/api/chat');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['message'], 'Что такое Flutter?');
      return http.Response(
        jsonEncode({'success': true, 'reply': 'Flutter — это UI-фреймворк', 'conversationId': 'conv_001'}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final api = ApiService(client: client);
    final reply = await api.sendMessage(message: 'Что такое Flutter?', role: 'assistant');
    expect(reply.reply, 'Flutter — это UI-фреймворк');
    expect(reply.conversationId, 'conv_001');
  });

  test('ApiService превращает ошибки сервера в понятные типы', () async {
    final api = ApiService(
      client: MockClient((_) async => http.Response.bytes(
          utf8.encode(jsonEncode({'success': false, 'error': 'Слишком много запросов'})), 429)),
    );
    expect(
      () => api.sendMessage(message: 'hi', role: 'assistant'),
      throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.rateLimit)),
    );
  });

  test('Нет сети → offline', () async {
    final api = ApiService(
      client: MockClient((_) async => throw http.ClientException('no network')),
    );
    expect(
      () => api.sendMessage(message: 'hi', role: 'assistant'),
      throwsA(isA<ApiException>().having((e) => e.type, 'type', ApiErrorType.offline)),
    );
  });

  // ---------- Widget-тест ----------
  testWidgets('Welcome Screen показывает название и кнопку', (tester) async {
    await tester.pumpWidget(MyAiAssistantApp(api: ApiService(client: MockClient((_) async => http.Response('{}', 200)))));
    expect(find.text('Мой AI-помощник'), findsOneWidget);
    expect(find.text('Начать общение'), findsOneWidget);
    expect(find.text('История чатов'), findsOneWidget);
  });
}
