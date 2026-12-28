import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Local per-chat preferences (pin / custom title / hidden) and per-chat mute.
/// The PC's sessions are never modified: these are phone-side overlays.
class ChatPref {
  const ChatPref({this.pinned = false, this.customTitle = '', this.hidden = false});

  final bool pinned;
  final String customTitle;
  final bool hidden;

  ChatPref copyWith({bool? pinned, String? customTitle, bool? hidden}) => ChatPref(
        pinned: pinned ?? this.pinned,
        customTitle: customTitle ?? this.customTitle,
        hidden: hidden ?? this.hidden,
      );

  Map<String, dynamic> toJson() => {
        if (pinned) 'pinned': true,
        if (customTitle.isNotEmpty) 'title': customTitle,
        if (hidden) 'hidden': true,
      };

  static ChatPref fromJson(dynamic j) {
    if (j is! Map) return const ChatPref();
    return ChatPref(
      pinned: j['pinned'] == true,
      customTitle: '${j['title'] ?? ''}'.trim(),
      hidden: j['hidden'] == true,
    );
  }
}

class ChatPrefsStore {
  static const _kChats = 'chat_prefs_v1';
  static const _kMuted = 'muted_chats_v1';

  static String keyFor(String projectId, String sessionId) => '$projectId|$sessionId';

  static Map<String, dynamic> _read(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final j = jsonDecode(raw);
      if (j is Map) return Map<String, dynamic>.from(j);
    } catch (_) {}
    return {};
  }

  static ChatPref get(SharedPreferences prefs, String projectId, String sessionId) =>
      ChatPref.fromJson(_read(prefs, _kChats)[keyFor(projectId, sessionId)]);

  static Map<String, ChatPref> all(SharedPreferences prefs) {
    final m = _read(prefs, _kChats);
    return {for (final e in m.entries) e.key: ChatPref.fromJson(e.value)};
  }

  static Future<void> _set(SharedPreferences prefs, String projectId, String sessionId, ChatPref p) async {
    final m = _read(prefs, _kChats);
    final k = keyFor(projectId, sessionId);
    if (!p.pinned && p.customTitle.isEmpty && !p.hidden) {
      m.remove(k);
    } else {
      m[k] = p.toJson();
    }
    await prefs.setString(_kChats, jsonEncode(m));
  }

  static Future<void> setPinned(SharedPreferences prefs, String projectId, String sessionId, bool pinned) async {
    final cur = get(prefs, projectId, sessionId);
    await _set(prefs, projectId, sessionId, cur.copyWith(pinned: pinned));
  }

  static Future<void> rename(SharedPreferences prefs, String projectId, String sessionId, String title) async {
    final cur = get(prefs, projectId, sessionId);
    await _set(prefs, projectId, sessionId, cur.copyWith(customTitle: title.trim()));
  }

  static Future<void> setHidden(SharedPreferences prefs, String projectId, String sessionId, bool hidden) async {
    final cur = get(prefs, projectId, sessionId);
    await _set(prefs, projectId, sessionId, cur.copyWith(hidden: hidden));
  }

  // ---- Mute (notifications only) ------------------------------------------

  static bool isMuted(SharedPreferences prefs, String projectId, String sessionId) =>
      _read(prefs, _kMuted)[keyFor(projectId, sessionId)] == true;

  static Set<String> mutedKeys(SharedPreferences prefs) =>
      _read(prefs, _kMuted).entries.where((e) => e.value == true).map((e) => e.key).toSet();

  static Future<void> setMuted(SharedPreferences prefs, String projectId, String sessionId, bool muted) async {
    final m = _read(prefs, _kMuted);
    final k = keyFor(projectId, sessionId);
    if (muted) {
      m[k] = true;
    } else {
      m.remove(k);
    }
    await prefs.setString(_kMuted, jsonEncode(m));
  }

  /// Carries the phone-side prefs (pin, title, hidden, mute) over to the new
  /// project and/or session id after a chat was moved on the PC.
  static Future<void> move(
    SharedPreferences prefs, {
    required String fromProjectId,
    required String fromSessionId,
    required String toProjectId,
    required String toSessionId,
  }) async {
    final from = keyFor(fromProjectId, fromSessionId);
    final to = keyFor(toProjectId, toSessionId);
    if (from == to) return;
    for (final storeKey in [_kChats, _kMuted]) {
      final m = _read(prefs, storeKey);
      if (!m.containsKey(from)) continue;
      final v = m.remove(from);
      if (!m.containsKey(to)) m[to] = v;
      await prefs.setString(storeKey, jsonEncode(m));
    }
  }
}
