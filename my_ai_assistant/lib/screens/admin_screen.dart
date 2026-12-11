import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api_service.dart';
import '../models/ai_role.dart';

/// Дополнительная функция: панель администратора —
/// статистика запросов, активность пользователей и расходы на API.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<ApiService>().getStats();
  }

  void _reload() => setState(() => _future = context.read<ApiService>().getStats());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Панель администратора'),
        actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.refresh))],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off, size: 48),
                  const SizedBox(height: 8),
                  Text('${snap.error}'),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _reload, child: const Text('Повторить')),
                ],
              ),
            );
          }
          final s = snap.data!;
          final byRole = (s['byRole'] as Map<String, dynamic>? ?? {});
          final byDay = (s['byDay'] as Map<String, dynamic>? ?? {});
          final days = byDay.keys.toList()..sort();
          final cost = (s['estimatedCostUsd'] as num? ?? 0).toDouble();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.6,
                children: [
                  _StatCard('Всего запросов', '${s['totalRequests']}', Icons.send),
                  _StatCard('Успешных', '${s['successRequests']}', Icons.check_circle_outline),
                  _StatCard('Ошибок', '${s['failedRequests']}', Icons.error_outline),
                  _StatCard('Диалогов', '${s['conversations']}', Icons.forum_outlined),
                  _StatCard('Сообщений', '${s['messages']}', Icons.chat_outlined),
                  _StatCard('Активных клиентов', '${s['activeClients']}', Icons.people_outline),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.attach_money),
                  title: Text('Расходы на API: \$${cost.toStringAsFixed(4)}'),
                  subtitle: Text(
                      'Токены: вход ${s['promptTokens']}, выход ${s['completionTokens']} · модель ${s['model']}\n'
                      'Оценка по тарифу модели, точная сумма — в кабинете OpenAI'),
                  isThreeLine: true,
                ),
              ),
              const SizedBox(height: 16),
              Text('Запросы по ролям', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (byRole.isEmpty) const Text('Пока нет данных'),
              for (final e in byRole.entries)
                _Bar(
                  label: AiRole.byId(e.key).title,
                  value: (e.value as num).toInt(),
                  max: byRole.values.fold<int>(1, (m, v) => (v as num).toInt() > m ? v.toInt() : m),
                ),
              const SizedBox(height: 16),
              Text('Активность по дням', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (days.isEmpty) const Text('Пока нет данных'),
              for (final d in days.reversed.take(7))
                _Bar(
                  label: d,
                  value: (byDay[d] as num).toInt(),
                  max: byDay.values.fold<int>(1, (m, v) => (v as num).toInt() > m ? v.toInt() : m),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  const _StatCard(this.title, this.value, this.icon);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: scheme.primary),
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            Text(title, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  const _Bar({required this.label, required this.value, required this.max});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, overflow: TextOverflow.ellipsis)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: value / max, minHeight: 12),
            ),
          ),
          SizedBox(width: 40, child: Text('$value', textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
