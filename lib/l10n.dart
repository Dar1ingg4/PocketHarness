import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/de.dart';
import 'l10n/es.dart';
import 'l10n/fr.dart';
import 'l10n/id.dart';
import 'l10n/it.dart';
import 'l10n/ja.dart';
import 'l10n/ko.dart';
import 'l10n/pl.dart';
import 'l10n/pt.dart';
import 'l10n/ru.dart';
import 'l10n/tr.dart';
import 'l10n/uk.dart';
import 'l10n/vi.dart';
import 'l10n/zh.dart';

/// Preference key that stores the UI language: 'system' or a language code.
const String kL10nPrefKey = 'app_language';

/// Lightweight UI translation layer.
///
/// English is the source language: the lookup key is the English text itself
/// (for strings with values it carries `{0}`, `{1}` placeholders, e.g.
/// `Updated {0}`). Every [Text] widget in the app is our wrapper from
/// `widgets/l10n_text.dart`, which translates its text at build time, so the
/// UI code keeps reading like plain English.
class L10n {
  L10n._();

  /// Language names shown in the picker (in their own language).
  static const Map<String, String> nativeNames = {
    'system': 'System',
    'en': 'English',
    'ru': 'Русский',
    'uk': 'Українська',
    'de': 'Deutsch',
    'fr': 'Français',
    'es': 'Español',
    'it': 'Italiano',
    'pt': 'Português',
    'pl': 'Polski',
    'tr': 'Türkçe',
    'vi': 'Tiếng Việt',
    'id': 'Bahasa Indonesia',
    'ja': '日本語',
    'ko': '한국어',
    'zh': '中文',
  };

  /// Translations by language code (English needs no table).
  static const Map<String, Map<String, String>> tables = {
    'ru': l10nRu,
    'uk': l10nUk,
    'de': l10nDe,
    'fr': l10nFr,
    'es': l10nEs,
    'it': l10nIt,
    'pt': l10nPt,
    'pl': l10nPl,
    'tr': l10nTr,
    'vi': l10nVi,
    'id': l10nId,
    'ja': l10nJa,
    'ko': l10nKo,
    'zh': l10nZh,
  };

  /// Currently active language code ('en' when nothing matches).
  static final ValueNotifier<String> language = ValueNotifier<String>('en');

  static String _preference = 'system';
  static String get preference => _preference;

  /// Resolves a saved preference to a supported language code.
  static String resolve(String pref, {String? systemCode}) {
    if (pref != 'system') {
      return tables.containsKey(pref) || pref == 'en' ? pref : 'en';
    }
    final code = systemCode ?? PlatformDispatcher.instance.locale.languageCode;
    if (code == 'en' || tables.containsKey(code)) return code;
    return 'en';
  }

  /// Loads the saved language preference at app start.
  static Future<void> load(SharedPreferences prefs) async {
    _preference = prefs.getString(kL10nPrefKey) ?? 'system';
    language.value = resolve(_preference);
  }

  /// Saves a new language preference and applies it right away.
  static Future<void> setPreference(SharedPreferences prefs, String pref) async {
    _preference = pref;
    await prefs.setString(kL10nPrefKey, pref);
    language.value = resolve(pref);
  }

  /// Translates [s] into the active language.
  static String t(String s) => lookup(language.value, s);

  /// Translates [s] into [lang]; returns [s] when there is no translation.
  static String lookup(String lang, String s) {
    if (lang == 'en' || s.isEmpty) return s;
    final table = tables[lang];
    if (table == null) return s;
    final exact = table[s];
    if (exact != null) return exact;
    final patterns = _patternsFor(lang);
    for (final p in patterns) {
      final m = p.re.firstMatch(s);
      if (m == null) continue;
      var out = p.template;
      for (var i = 0; i < m.groupCount; i++) {
        out = out.replaceAll('{$i}', m.group(i + 1) ?? '');
      }
      return out;
    }
    return s;
  }

  static final Map<String, List<_PatternRule>> _patternCache = {};

  static List<_PatternRule> _patternsFor(String lang) {
    final cached = _patternCache[lang];
    if (cached != null) return cached;
    final table = tables[lang] ?? const <String, String>{};
    final rules = <_PatternRule>[];
    table.forEach((key, value) {
      if (!key.contains('{0}')) return;
      final parts = key.split(RegExp(r'\{\d+\}'));
      final buf = StringBuffer('^');
      for (var i = 0; i < parts.length; i++) {
        buf.write(RegExp.escape(parts[i]));
        if (i < parts.length - 1) buf.write(i == parts.length - 2 ? '(.*)' : '(.*?)');
      }
      buf.write(r'$');
      rules.add(_PatternRule(RegExp(buf.toString(), dotAll: true), value));
    });
    // Longer (more specific) keys first so "A {0}" does not swallow "A B {0}".
    rules.sort((a, b) => b.re.pattern.length.compareTo(a.re.pattern.length));
    _patternCache[lang] = rules;
    return rules;
  }
}

class _PatternRule {
  const _PatternRule(this.re, this.template);

  final RegExp re;
  final String template;
}

/// Makes the widgets below it rebuild when the UI language changes.
class L10nScope extends InheritedNotifier<ValueNotifier<String>> {
  const L10nScope({super.key, required ValueNotifier<String> super.notifier, required super.child});

  /// Returns the active language code and subscribes [context] to changes.
  static String of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<L10nScope>();
    return scope?.notifier?.value ?? L10n.language.value;
  }
}

/// Translates a string inside a build method and subscribes the widget to
/// language changes (use it for tooltips, hints, notification titles, ...).
String tr(BuildContext context, String s) {
  L10nScope.of(context);
  return L10n.t(s);
}
