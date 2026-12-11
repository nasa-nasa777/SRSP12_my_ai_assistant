import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../config/api_config.dart';
import '../data/api_service.dart';

/// Диалог настройки адреса Backend (нужен, если запускаешь на реальном телефоне).
Future<void> showSettingsDialog(BuildContext context) async {
  final api = context.read<ApiService>();
  final controller = TextEditingController(text: api.baseUrl);
  String? checkResult;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Адрес сервера'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Backend URL',
                hintText: 'http://10.0.2.2:3000',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Эмулятор Android: http://10.0.2.2:3000\n'
              'Chrome / Windows: http://localhost:3000\n'
              'Телефон: http://<IP компьютера>:3000',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            if (checkResult != null) ...[
              const SizedBox(height: 8),
              Text(checkResult!),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => controller.text = ApiConfig.defaultBaseUrl,
            child: const Text('По умолчанию'),
          ),
          TextButton(
            onPressed: () async {
              await api.saveBaseUrl(controller.text);
              try {
                final h = await api.health();
                setState(() => checkResult =
                    '✅ Сервер работает. Модель: ${h['model']}${h['hasKey'] == true || h['mockMode'] == true ? '' : '\n⚠️ На сервере не задан ключ OpenAI'}');
              } on ApiException catch (e) {
                setState(() => checkResult = '❌ ${e.message}');
              }
            },
            child: const Text('Проверить'),
          ),
          FilledButton(
            onPressed: () async {
              await api.saveBaseUrl(controller.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    ),
  );
}
