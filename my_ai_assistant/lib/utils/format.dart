String _two(int n) => n.toString().padLeft(2, '0');

/// 14:05
String formatTime(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

/// 10.12.2026 14:05
String formatDateTime(DateTime t) =>
    '${_two(t.day)}.${_two(t.month)}.${t.year} ${formatTime(t)}';
