import 'package:flutter/material.dart';

/// Роль AI-помощника (дополнительная функция «Выбор роли AI»).
/// Сам System Prompt для каждой роли лежит на сервере (backend/src/roles.js).
class AiRole {
  final String id;
  final String title;
  final String description;
  final IconData icon;

  const AiRole({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });

  static const List<AiRole> all = [
    AiRole(
      id: 'assistant',
      title: 'Ассистент',
      description: 'Отвечает на любые вопросы',
      icon: Icons.smart_toy_outlined,
    ),
    AiRole(
      id: 'teacher',
      title: 'Преподаватель',
      description: 'Объясняет простыми словами',
      icon: Icons.school_outlined,
    ),
    AiRole(
      id: 'programmer',
      title: 'Программист',
      description: 'Помогает с кодом',
      icon: Icons.code,
    ),
    AiRole(
      id: 'translator',
      title: 'Переводчик',
      description: 'Переводит тексты',
      icon: Icons.translate,
    ),
    AiRole(
      id: 'consultant',
      title: 'Консультант',
      description: 'Советы и решения задач',
      icon: Icons.business_center_outlined,
    ),
  ];

  static AiRole byId(String? id) =>
      all.firstWhere((r) => r.id == id, orElse: () => all.first);
}
