import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart' show normalizeBridgeAddress;

/// Keeps the composer text per session, so a half-written task survives
/// switching chats, locking the phone or Android killing the app.
class DraftStore {
  static String _key(String baseUrl, String projectId, String sessionId) =>
      'draft_v1|${normalizeBridgeAddress(baseUrl).toLowerCase()}|$projectId|$sessionId';

  static String load(SharedPreferences prefs, String baseUrl, String projectId, String sessionId) {
    return prefs.getString(_key(baseUrl, projectId, sessionId)) ?? '';
  }

  static Future<void> save(
    SharedPreferences prefs,
    String baseUrl,
    String projectId,
    String sessionId,
    String text,
  ) async {
    final key = _key(baseUrl, projectId, sessionId);
    if (text.trim().isEmpty) {
      if (prefs.containsKey(key)) await prefs.remove(key);
      return;
    }
    await prefs.setString(key, text);
  }

  static Future<void> clear(SharedPreferences prefs, String baseUrl, String projectId, String sessionId) async {
    final key = _key(baseUrl, projectId, sessionId);
    if (prefs.containsKey(key)) await prefs.remove(key);
  }

  /// Keeps the half-written message when a chat is moved to another project.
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
    final text = prefs.getString(from);
    if (text != null && !prefs.containsKey(to)) await prefs.setString(to, text);
    await prefs.remove(from);
  }
}
