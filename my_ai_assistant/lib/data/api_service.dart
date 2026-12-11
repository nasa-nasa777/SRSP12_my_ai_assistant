import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/conversation.dart';

/// Типы ошибок — по ним экран показывает нужное состояние.
enum ApiErrorType { offline, timeout, server, rateLimit, validation }

class ApiException implements Exception {
  final ApiErrorType type;
  final String message;
  const ApiException(this.type, this.message);

  @override
  String toString() => message;
}

/// Ответ AI (обычный режим).
class ChatReply {
  final String reply;
  final String conversationId;
  final DateTime time;
  const ChatReply(this.reply, this.conversationId, this.time);
}

/// Событие потокового ответа (Streaming Response).
class StreamEvent {
  final String type; // start | delta | done
  final String text;
  final String? conversationId;
  const StreamEvent(this.type, {this.text = '', this.conversationId});
}

/// Весь обмен данными с Backend. Flutter общается ТОЛЬКО с нашим сервером,
/// а сервер уже ходит в OpenAI — ключ в приложении не нужен.
class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String baseUrl = ApiConfig.defaultBaseUrl;
  bool streamingEnabled = true;

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    baseUrl = prefs.getString(ApiConfig.prefsBaseUrlKey) ?? ApiConfig.defaultBaseUrl;
    streamingEnabled = prefs.getBool(ApiConfig.prefsStreamingKey) ?? true;
  }

  Future<void> saveBaseUrl(String url) async {
    var clean = url.trim();
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    baseUrl = clean.isEmpty ? ApiConfig.defaultBaseUrl : clean;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConfig.prefsBaseUrlKey, baseUrl);
  }

  Future<void> saveStreaming(bool value) async {
    streamingEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(ApiConfig.prefsStreamingKey, value);
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  static const _jsonHeaders = {'Content-Type': 'application/json'};

  // ---------- Общая обработка ошибок ----------

  ApiException _fromResponse(int status, String body) {
    String message = 'Ошибка сервера ($status)';
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      message = (json['error'] as String?) ?? message;
    } catch (_) {}
    if (status == 429) return ApiException(ApiErrorType.rateLimit, message);
    if (status == 504) return ApiException(ApiErrorType.timeout, message);
    if (status == 400) return ApiException(ApiErrorType.validation, message);
    return ApiException(ApiErrorType.server, message);
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(ApiConfig.timeout);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
          ApiErrorType.timeout, 'Превышено время ожидания ответа');
    } on http.ClientException {
      throw const ApiException(ApiErrorType.offline,
          'Нет подключения к интернету или сервер недоступен');
    } on FormatException {
      throw const ApiException(ApiErrorType.server, 'Некорректный ответ сервера');
    }
  }

  Future<Map<String, dynamic>> _getJson(String path) => _guard(() async {
        final res = await _client.get(_uri(path));
        if (res.statusCode != 200) throw _fromResponse(res.statusCode, res.body);
        return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      });

  // ---------- Чат ----------

  /// POST /api/chat — обязательный endpoint из задания.
  Future<ChatReply> sendMessage({
    required String message,
    String? conversationId,
    required String role,
  }) =>
      _guard(() async {
        final res = await _client.post(
          _uri('/api/chat'),
          headers: _jsonHeaders,
          body: jsonEncode({
            'message': message,
            if (conversationId != null) 'conversationId': conversationId,
            'role': role,
          }),
        );
        final body = utf8.decode(res.bodyBytes);
        if (res.statusCode != 200) throw _fromResponse(res.statusCode, body);
        final json = jsonDecode(body) as Map<String, dynamic>;
        return ChatReply(
          json['reply'] as String,
          json['conversationId'] as String,
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
              DateTime.now(),
        );
      });

  /// POST /api/chat/stream — ответ приходит по кусочкам (Server-Sent Events).
  Stream<StreamEvent> streamMessage({
    required String message,
    String? conversationId,
    required String role,
  }) async* {
    final request = http.Request('POST', _uri('/api/chat/stream'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({
        'message': message,
        if (conversationId != null) 'conversationId': conversationId,
        'role': role,
      });

    final http.StreamedResponse response =
        await _guard(() => _client.send(request));

    if (response.statusCode != 200) {
      final body = await response.stream.bytesToString();
      throw _fromResponse(response.statusCode, body);
    }

    try {
      final lines = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(ApiConfig.timeout);
      await for (final line in lines) {
        if (!line.startsWith('data:')) continue;
        final data = jsonDecode(line.substring(5).trim()) as Map<String, dynamic>;
        final type = data['type'] as String? ?? '';
        if (type == 'error') {
          final code = data['code'] as String? ?? '';
          throw ApiException(
            code == 'TIMEOUT' ? ApiErrorType.timeout : ApiErrorType.server,
            data['error'] as String? ?? 'Ошибка сервера',
          );
        }
        yield StreamEvent(
          type,
          text: (type == 'done' ? data['reply'] : data['text']) as String? ?? '',
          conversationId: data['conversationId'] as String?,
        );
      }
    } on TimeoutException {
      throw const ApiException(
          ApiErrorType.timeout, 'Превышено время ожидания ответа');
    } on http.ClientException {
      throw const ApiException(
          ApiErrorType.offline, 'Соединение с сервером прервано');
    }
  }

  // ---------- История ----------

  Future<List<Conversation>> getConversations() async {
    final json = await _getJson('/api/conversations');
    return (json['conversations'] as List<dynamic>)
        .map((c) => Conversation.fromJson(c as Map<String, dynamic>))
        .toList();
  }

  Future<Conversation> getConversation(String id) async {
    final json = await _getJson('/api/conversations/$id');
    return Conversation.fromJson(json['conversation'] as Map<String, dynamic>);
  }

  Future<void> deleteConversation(String id) => _guard(() async {
        final res = await _client.delete(_uri('/api/conversations/$id'));
        if (res.statusCode != 200) {
          throw _fromResponse(res.statusCode, utf8.decode(res.bodyBytes));
        }
      });

  // ---------- Админ-панель ----------

  Future<Map<String, dynamic>> getStats() async {
    final json = await _getJson('/api/admin/stats');
    return json['stats'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> health() => _getJson('/api/health');
}
