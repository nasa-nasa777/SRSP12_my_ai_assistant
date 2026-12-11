import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/history/history_cubit.dart';
import '../data/api_service.dart';
import '../models/ai_role.dart';
import '../models/conversation.dart';
import '../utils/format.dart';

/// Экран 3. Chat History Screen.
/// Возвращает через Navigator.pop id выбранного диалога или [newChat].
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  static const newChat = '__new__';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => HistoryCubit(ctx.read<ApiService>())..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('История чатов')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.pop(context, newChat),
          icon: const Icon(Icons.add),
          label: const Text('Новый чат'),
        ),
        body: BlocBuilder<HistoryCubit, HistoryState>(
          builder: (context, state) {
            final cubit = context.read<HistoryCubit>();
            if (state.loading && state.conversations.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.error != null && state.conversations.isEmpty) {
              return _Message(
                icon: Icons.cloud_off,
                text: state.error!,
                action: FilledButton(onPressed: cubit.load, child: const Text('Повторить')),
              );
            }
            if (state.conversations.isEmpty) {
              return const _Message(
                icon: Icons.forum_outlined,
                text: 'Пока нет диалогов.\nНажмите «Новый чат», чтобы начать.',
              );
            }
            return RefreshIndicator(
              onRefresh: cubit.load,
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: state.conversations.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) =>
                    _ConversationTile(conversation: state.conversations[i]),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;
  const _ConversationTile({required this.conversation});

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить диалог?'),
        content: Text('«${conversation.title}» будет удалён без возможности восстановления.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Удалить')),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _delete(BuildContext context) async {
    final cubit = context.read<HistoryCubit>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirmDelete(context)) return;
    final error = await cubit.delete(conversation.id);
    messenger.showSnackBar(SnackBar(content: Text(error ?? 'Диалог удалён')));
  }

  @override
  Widget build(BuildContext context) {
    final role = AiRole.byId(conversation.role);
    return ListTile(
      leading: CircleAvatar(child: Icon(role.icon)),
      title: Text(conversation.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${role.title} · создан ${formatDateTime(conversation.createdAt)}\n'
        '${conversation.lastMessage}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: true,
      trailing: IconButton(
        tooltip: 'Удалить',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _delete(context),
      ),
      onTap: () => Navigator.pop(context, conversation.id),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
