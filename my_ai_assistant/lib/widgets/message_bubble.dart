import 'package:flutter/material.dart';

import '../models/chat_message.dart';
import '../utils/format.dart';

/// Пузырь сообщения: пользователь справа, AI слева, внизу — время.
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onRetry;

  const MessageBubble({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.isUser;
    final failed = message.status == MessageStatus.failed;

    final bg = isUser
        ? (failed ? scheme.errorContainer : scheme.primary)
        : scheme.surfaceContainerHighest;
    final fg = isUser
        ? (failed ? scheme.onErrorContainer : scheme.onPrimary)
        : scheme.onSurface;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        child: Column(
          crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SelectableText(
                    message.text.isEmpty ? '…' : message.text,
                    style: TextStyle(color: fg, fontSize: 15, height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatTime(message.time),
                        style: TextStyle(color: fg.withValues(alpha: 0.7), fontSize: 11),
                      ),
                      if (isUser) ...[
                        const SizedBox(width: 4),
                        Icon(
                          switch (message.status) {
                            MessageStatus.sending => Icons.schedule,
                            MessageStatus.failed => Icons.error_outline,
                            MessageStatus.sent => Icons.done_all,
                          },
                          size: 14,
                          color: fg.withValues(alpha: 0.8),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (failed)
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Не отправлено. Повторить'),
                style: TextButton.styleFrom(foregroundColor: scheme.error),
              ),
          ],
        ),
      ),
    );
  }
}
