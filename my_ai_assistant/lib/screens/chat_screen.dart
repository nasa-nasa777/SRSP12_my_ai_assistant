import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/chat/chat_bloc.dart';
import '../bloc/chat/chat_event.dart';
import '../bloc/chat/chat_state.dart';
import '../data/api_service.dart';
import '../models/ai_role.dart';
import '../widgets/message_bubble.dart';
import '../widgets/typing_indicator.dart';
import 'admin_screen.dart';
import 'history_screen.dart';

/// Экран 2. Chat Screen.
class ChatScreen extends StatelessWidget {
  final String? conversationId;
  const ChatScreen({super.key, this.conversationId});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => ChatBloc(ctx.read<ApiService>())..add(ChatOpened(conversationId)),
      child: const _ChatView(),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView();

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    context.read<ChatBloc>().add(ChatMessageSent(text));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _openHistory() async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const HistoryScreen()),
    );
    if (id == null || !mounted) return;
    context.read<ChatBloc>().add(ChatOpened(id == HistoryScreen.newChat ? null : id));
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChatBloc, ChatState>(
      listenWhen: (prev, curr) =>
          prev.messages.length != curr.messages.length ||
          prev.messages.lastOrNull?.text != curr.messages.lastOrNull?.text ||
          prev.isSending != curr.isSending,
      listener: (context, state) {
        _scrollToBottom();
        // Очистка поля ввода только после успешной отправки.
        if (!state.isSending && state.status == ChatStatus.success) {
          _input.clear();
        }
      },
      builder: (context, state) {
        final role = AiRole.byId(state.role);
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                const Hero(
                  tag: 'logo',
                  child: CircleAvatar(child: Icon(Icons.auto_awesome, size: 20)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Мой AI-помощник', style: TextStyle(fontSize: 17)),
                      Text(
                        state.isSending ? 'печатает…' : role.title,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              _RoleMenu(current: role, enabled: !state.isSending),
              IconButton(
                tooltip: 'Новый чат',
                icon: const Icon(Icons.add_comment_outlined),
                onPressed: state.isSending
                    ? null
                    : () {
                        _input.clear();
                        context.read<ChatBloc>().add(const ChatOpened());
                      },
              ),
              IconButton(
                tooltip: 'История',
                icon: const Icon(Icons.history),
                onPressed: state.isSending ? null : _openHistory,
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'stream') {
                    context
                        .read<ChatBloc>()
                        .add(ChatStreamingToggled(!state.streamingEnabled));
                  } else if (v == 'admin') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdminScreen()),
                    );
                  }
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: 'stream',
                    checked: state.streamingEnabled,
                    child: const Text('Потоковый ответ'),
                  ),
                  const PopupMenuItem(
                    value: 'admin',
                    child: ListTile(
                      leading: Icon(Icons.admin_panel_settings_outlined),
                      title: Text('Панель администратора'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (state.hasError) _ErrorBanner(state: state),
                Expanded(child: _buildMessages(context, state)),
                _InputBar(
                  controller: _input,
                  sending: state.isSending,
                  onSend: _send,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMessages(BuildContext context, ChatState state) {
    if (state.isLoadingHistory) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.messages.isEmpty) {
      return _EmptyChat(
        role: AiRole.byId(state.role),
        onExample: (text) {
          _input.text = text;
          _send();
        },
      );
    }
    final last = state.messages.last;
    // Пока ждём — показываем индикатор набора (если ответ AI ещё не начал приходить).
    final showTyping = state.isSending && last.isUser;
    final items = state.messages.reversed.toList();
    return ListView.builder(
      controller: _scroll,
      reverse: true, // новые сообщения внизу, прокрутка истории вверх
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: items.length + (showTyping ? 1 : 0),
      itemBuilder: (context, i) {
        if (showTyping && i == 0) return const TypingIndicator();
        final m = items[showTyping ? i - 1 : i];
        return MessageBubble(
          key: ValueKey(m.id),
          message: m,
          onRetry: () => context.read<ChatBloc>().add(ChatRetryRequested(m.id)),
        );
      },
    );
  }
}

class _RoleMenu extends StatelessWidget {
  final AiRole current;
  final bool enabled;
  const _RoleMenu({required this.current, required this.enabled});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      enabled: enabled,
      tooltip: 'Роль AI',
      icon: Icon(current.icon),
      onSelected: (id) {
        context.read<ChatBloc>().add(ChatRoleChanged(id));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Роль AI: ${AiRole.byId(id).title}')),
        );
      },
      itemBuilder: (_) => [
        for (final r in AiRole.all)
          PopupMenuItem(
            value: r.id,
            child: ListTile(
              leading: Icon(r.icon),
              title: Text(r.title),
              subtitle: Text(r.description),
              trailing: r.id == current.id ? const Icon(Icons.check) : null,
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final ChatState state;
  const _ErrorBanner({required this.state});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, String title) = switch (state.status) {
      ChatStatus.offline => (Icons.wifi_off, 'Нет подключения'),
      ChatStatus.timeout => (Icons.timer_off_outlined, 'Превышено время ожидания'),
      _ => (Icons.error_outline, 'Ошибка'),
    };
    return Material(
      color: scheme.errorContainer,
      child: ListTile(
        leading: Icon(icon, color: scheme.onErrorContainer),
        title: Text(title,
            style: TextStyle(color: scheme.onErrorContainer, fontWeight: FontWeight.bold)),
        subtitle: Text(state.errorMessage ?? '',
            style: TextStyle(color: scheme.onErrorContainer)),
        trailing: IconButton(
          icon: Icon(Icons.close, color: scheme.onErrorContainer),
          onPressed: () => context.read<ChatBloc>().add(const ChatErrorDismissed()),
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  final AiRole role;
  final ValueChanged<String> onExample;
  const _EmptyChat({required this.role, required this.onExample});

  static const _examples = [
    'Что такое Flutter?',
    'Объясни паттерн BLoC простыми словами',
    'Переведи на английский: Привет, как дела?',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(role.icon, size: 64, color: scheme.primary),
            const SizedBox(height: 12),
            Text('Начните диалог', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Роль: ${role.title} — ${role.description}',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final e in _examples)
                  ActionChip(label: Text(e), onPressed: () => onExample(e)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  const _InputBar({required this.controller, required this.sending, required this.onSend});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 5,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: 'Напишите сообщение…',
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Пока идёт запрос — кнопка заблокирована и показывает загрузку.
          IconButton.filled(
            onPressed: sending ? null : onSend,
            icon: sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
    );
  }
}
