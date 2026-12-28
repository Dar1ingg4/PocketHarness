import '../desktop_models.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// HH:mm:ss of an epoch-ms timestamp, or a dash when absent.
String formatClock(int ms) {
  if (ms <= 0) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}';
}

/// dd.MM.yyyy HH:mm of an epoch-ms timestamp, or a dash when absent.
String formatDateTime(int ms) {
  if (ms <= 0) return '—';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${_two(d.day)}.${_two(d.month)}.${d.year} ${_two(d.hour)}:${_two(d.minute)}';
}

/// mm:ss countdown from a remaining-milliseconds value.
String formatCountdown(int ms) {
  if (ms <= 0) return '00:00';
  final s = ms ~/ 1000;
  return '${_two(s ~/ 60)}:${_two(s % 60)}';
}

/// Compact "key=value · key=value" summary of an audit event's fields.
String auditSummary(AuditEvent e) {
  if (e.data.isEmpty) return '';
  final parts = <String>[];
  e.data.forEach((k, v) {
    String text;
    if (v is bool) {
      text = v ? 'yes' : 'no';
    } else if (v is List) {
      text = v.join(',');
    } else if (v == null) {
      text = '—';
    } else {
      text = '$v';
    }
    if (text.length > 90) text = '${text.substring(0, 88)}…';
    parts.add('$k: $text');
  });
  return parts.join(' · ');
}
