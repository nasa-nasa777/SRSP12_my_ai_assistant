import 'package:flutter/material.dart';

import '../widgets/settings_dialog.dart';
import 'chat_screen.dart';
import 'history_screen.dart';

/// Экран 1. Welcome Screen: логотип, название, возможности, кнопка «Начать общение».
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _features = [
    (Icons.chat_bubble_outline, 'Задавайте любые вопросы искусственному интеллекту'),
    (Icons.bolt, 'Ответы в реальном времени — текст появляется по мере генерации'),
    (Icons.history, 'История диалогов сохраняется, к ней можно вернуться'),
    (Icons.person_outline, 'Выбор роли: преподаватель, программист, переводчик, консультант'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Настройки сервера',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => showSettingsDialog(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  Hero(
                    tag: 'logo',
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [scheme.primary, scheme.tertiary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Icon(Icons.auto_awesome, size: 56, color: scheme.onPrimary),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Мой AI-помощник',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Умный чат с искусственным интеллектом прямо в телефоне',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 16),
                  ),
                  const SizedBox(height: 32),
                  for (final f in _features)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: scheme.primaryContainer,
                            child: Icon(f.$1, color: scheme.onPrimaryContainer),
                          ),
                          const SizedBox(width: 16),
                          Expanded(child: Text(f.$2, style: const TextStyle(fontSize: 15))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Начать общение', style: TextStyle(fontSize: 17)),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ChatScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.history),
                      label: const Text('История чатов'),
                      onPressed: () async {
                        final id = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(builder: (_) => const HistoryScreen()),
                        );
                        if (id == null || !context.mounted) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                                conversationId: id == HistoryScreen.newChat ? null : id),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
