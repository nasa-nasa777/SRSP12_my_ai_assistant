import 'package:flutter/foundation.dart';

/// Настройки подключения к Backend.
/// API-ключ OpenAI здесь НЕ хранится — он только на сервере (backend/.env).
class ApiConfig {
  ApiConfig._();

  /// Адрес сервера по умолчанию:
  /// - Android-эмулятор видит компьютер по адресу 10.0.2.2
  /// - Chrome / Windows — по localhost
  static String get defaultBaseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  /// Сколько ждём ответа сервера, после этого — состояние Timeout.
  static const Duration timeout = Duration(seconds: 45);

  static const String prefsBaseUrlKey = 'base_url';
  static const String prefsStreamingKey = 'streaming_enabled';
}
