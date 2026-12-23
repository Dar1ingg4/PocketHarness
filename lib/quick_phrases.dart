import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One user-defined quick phrase shown above the keyboard.
class QuickPhrase {
  const QuickPhrase({required this.id, required this.text});

  final String id;
  final String text;

  String get label => text;

  Map<String, dynamic> toJson() => {'id': id, 'text': text};

  static QuickPhrase? fromJson(dynamic j) {
    if (j is! Map) return null;
    final id = '${j['id'] ?? ''}'.trim();
    final text = '${j['text'] ?? ''}'.trim();
    if (id.isEmpty || text.isEmpty) return null;
    return QuickPhrase(id: id, text: text);
  }
}

/// Persistent list of quick phrases (Settings → Quick phrases). Defaults are
/// used until the user edits the list for the first time.
class QuickPhraseStore {
  static const _kPhrases = 'quick_phrases_v1';

  static const List<String> defaults = [
    'Continue',
    'Run tests',
    'Show git diff',
    '/compact',
  ];

  static List<QuickPhrase> load(SharedPreferences prefs) {
    final raw = prefs.getString(_kPhrases);
    if (raw == null) {
      return [for (var i = 0; i < defaults.length; i++) QuickPhrase(id: 'default_$i', text: defaults[i])];
    }
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return list.map(QuickPhrase.fromJson).whereType<QuickPhrase>().toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(SharedPreferences prefs, List<QuickPhrase> phrases) async {
    await prefs.setString(_kPhrases, jsonEncode(phrases.map((p) => p.toJson()).toList()));
  }

  static Future<List<QuickPhrase>> add(SharedPreferences prefs, String text) async {
    final t = text.trim();
    final list = load(prefs);
    if (t.isEmpty) return list;
    final id = 'q_${DateTime.now().microsecondsSinceEpoch}';
    if (list.any((p) => p.text == t)) return list;
    final out = [...list, QuickPhrase(id: id, text: t)];
    await save(prefs, out);
    return out;
  }

  static Future<List<QuickPhrase>> update(SharedPreferences prefs, String id, String text) async {
    final t = text.trim();
    final list = load(prefs);
    final i = list.indexWhere((p) => p.id == id);
    if (i < 0 || t.isEmpty || list.any((p) => p.text == t && p.id != id)) return list;
    list[i] = QuickPhrase(id: id, text: t);
    await save(prefs, list);
    return list;
  }

  static Future<List<QuickPhrase>> remove(SharedPreferences prefs, String id) async {
    final list = load(prefs)..removeWhere((p) => p.id == id);
    await save(prefs, list);
    return list;
  }
}
