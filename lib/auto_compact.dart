import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart' show normalizeBridgeAddress;

/// Per-session auto-compact setting: when the session context reaches
/// [threshold] tokens and the agent is idle, PocketHarness sends `/compact`.
class AutoCompactConfig {
  const AutoCompactConfig({required this.enabled, required this.threshold});

  final bool enabled;
  final int threshold;

  static const int defaultThreshold = 100000;
  static const int minThreshold = 1000;
  static const int maxThreshold = 10000000;

  static const AutoCompactConfig disabled = AutoCompactConfig(enabled: false, threshold: defaultThreshold);

  AutoCompactConfig copyWith({bool? enabled, int? threshold}) =>
      AutoCompactConfig(enabled: enabled ?? this.enabled, threshold: threshold ?? this.threshold);

  Map<String, dynamic> toJson() => {'enabled': enabled, 'threshold': threshold};

  factory AutoCompactConfig.fromJson(Map<String, dynamic> j) {
    final t = j['threshold'];
    final threshold = t is num ? t.toInt() : defaultThreshold;
    return AutoCompactConfig(
      enabled: j['enabled'] == true,
      threshold: threshold.clamp(minThreshold, maxThreshold),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AutoCompactConfig && other.enabled == enabled && other.threshold == threshold;

  @override
  int get hashCode => Object.hash(enabled, threshold);
}

/// Remembers auto-compact per host + project + session.
class AutoCompactStore {
  static const _prefix = 'auto_compact_v1:';

  static String _key(String baseUrl, String projectId, String sessionId) =>
      '$_prefix${normalizeBridgeAddress(baseUrl).toLowerCase()}|$projectId|$sessionId';

  static AutoCompactConfig load(
    SharedPreferences prefs,
    String baseUrl,
    String projectId,
    String sessionId,
  ) {
    final raw = prefs.getString(_key(baseUrl, projectId, sessionId));
    if (raw == null || raw.isEmpty) return AutoCompactConfig.disabled;
    try {
      final j = jsonDecode(raw);
      if (j is Map) return AutoCompactConfig.fromJson(Map<String, dynamic>.from(j));
    } catch (_) {
      // Corrupt entry: fall back to "off".
    }
    return AutoCompactConfig.disabled;
  }

  static Future<void> save(
    SharedPreferences prefs,
    String baseUrl,
    String projectId,
    String sessionId,
    AutoCompactConfig config,
  ) =>
      prefs.setString(_key(baseUrl, projectId, sessionId), jsonEncode(config.toJson()));

  static Future<void> clear(SharedPreferences prefs, String baseUrl, String projectId, String sessionId) =>
      prefs.remove(_key(baseUrl, projectId, sessionId));

  /// Keeps the auto-compact setting when a chat is moved to another project.
  static Future<void> move(
    SharedPreferences prefs,
    String baseUrl, {
    required String fromProjectId,
    required String fromSessionId,
    required String toProjectId,
    required String toSessionId,
  }) async {
    final from = _key(baseUrl, fromProjectId, fromSessionId);
    final to = _key(baseUrl, toProjectId, toSessionId);
    if (from == to || !prefs.containsKey(from)) return;
    final raw = prefs.getString(from);
    if (raw != null && !prefs.containsKey(to)) await prefs.setString(to, raw);
    await prefs.remove(from);
  }

  /// Every enabled session of this host, keyed by `projectId\u0000sessionId`
  /// (the same shape as `sessionKey` in notification_center.dart).
  static Map<String, AutoCompactConfig> all(SharedPreferences prefs, String baseUrl) {
    final prefix = '$_prefix${normalizeBridgeAddress(baseUrl).toLowerCase()}|';
    final out = <String, AutoCompactConfig>{};
    for (final k in prefs.getKeys()) {
      if (!k.startsWith(prefix)) continue;
      final rest = k.substring(prefix.length);
      final i = rest.indexOf('|');
      if (i <= 0) continue;
      final pid = rest.substring(0, i);
      final sid = rest.substring(i + 1);
      final cfg = load(prefs, baseUrl, pid, sid);
      if (cfg.enabled) out['$pid\u0000$sid'] = cfg;
    }
    return out;
  }

  /// True when the session context has reached the configured limit.
  static bool due(int? contextTokens, AutoCompactConfig config) =>
      config.enabled && contextTokens != null && contextTokens >= config.threshold;
}
