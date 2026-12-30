// Offline outbox: messages the user tried to send while the PC was not
// reachable (no Wi-Fi / Tailscale, PC asleep, gateway stopped).
//
// They are stored on the phone in SharedPreferences, shown above the composer
// as "Waiting for connection", and sent automatically as soon as the session
// reaches the PC again. One message can carry attachment references (uploaded
// file ids / host paths) just like a normal prompt.
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.baseUrl,
    required this.projectId,
    required this.sessionId,
    required this.text,
    this.attachments = const [],
    this.createdAt = 0,
  });

  final String id;
  final String baseUrl;
  final String projectId;
  final String sessionId;
  final String text;

  /// Entries for `POST /api/control/prompt` → `attachments`
  /// (`{id: ...}` for user storage, `{hostPath: ...}` for host storage).
  final List<Map<String, dynamic>> attachments;
  final int createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'baseUrl': baseUrl,
        'projectId': projectId,
        'sessionId': sessionId,
        'text': text,
        'attachments': attachments,
        'createdAt': createdAt,
      };

  factory OutboxItem.fromJson(Map<String, dynamic> j) => OutboxItem(
        id: '${j['id'] ?? ''}',
        baseUrl: '${j['baseUrl'] ?? ''}',
        projectId: '${j['projectId'] ?? ''}',
        sessionId: '${j['sessionId'] ?? ''}',
        text: '${j['text'] ?? ''}',
        attachments: [
          for (final a in (j['attachments'] is List ? j['attachments'] as List : const []))
            if (a is Map) Map<String, dynamic>.from(a),
        ],
        createdAt: j['createdAt'] is int ? j['createdAt'] as int : int.tryParse('${j['createdAt'] ?? ''}') ?? 0,
      );
}

class OutboxStore {
  OutboxStore._();

  static const String _key = 'outbox_v1';
  static final Random _rand = Random();

  static String _newId() {
    final now = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = _rand.nextInt(1 << 30).toRadixString(36);
    return 'out_${now}_$r';
  }

  static List<OutboxItem> load(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final e in decoded)
          if (e is Map) OutboxItem.fromJson(Map<String, dynamic>.from(e)),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _save(SharedPreferences prefs, List<OutboxItem> items) async {
    await prefs.setString(_key, jsonEncode([for (final i in items) i.toJson()]));
  }

  /// Items waiting for one chat on one host.
  static List<OutboxItem> forSession(
    SharedPreferences prefs,
    String baseUrl,
    String projectId,
    String sessionId,
  ) {
    return load(prefs)
        .where((i) => i.baseUrl == baseUrl && i.projectId == projectId && i.sessionId == sessionId)
        .toList();
  }

  static Future<OutboxItem> add(
    SharedPreferences prefs, {
    required String baseUrl,
    required String projectId,
    required String sessionId,
    required String text,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    final item = OutboxItem(
      id: _newId(),
      baseUrl: baseUrl,
      projectId: projectId,
      sessionId: sessionId,
      text: text,
      attachments: attachments,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final all = load(prefs).toList()..add(item);
    await _save(prefs, all);
    return item;
  }

  static Future<void> remove(SharedPreferences prefs, String id) async {
    final all = load(prefs).where((i) => i.id != id).toList();
    await _save(prefs, all);
  }
}
