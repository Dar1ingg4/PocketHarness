import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:shared_preferences/shared_preferences.dart';

/// Accent colours offered in Settings → Appearance.
class AccentChoice {
  const AccentChoice(this.id, this.label, this.color);
  final String id;
  final String label;
  final int color;
}

const List<AccentChoice> kAccentChoices = [
  AccentChoice('blue', 'Blue', 0xFF2B7FFF),
  AccentChoice('violet', 'Violet', 0xFF7C5CFF),
  AccentChoice('green', 'Green', 0xFF2FA36B),
  AccentChoice('orange', 'Orange', 0xFFE8873A),
  AccentChoice('pink', 'Pink', 0xFFD9578A),
];

/// Id of the user-defined accent slot (see [ThemeController.setCustomAccent]).
const String kCustomAccentId = 'custom';

/// Starting colour of the custom slot before the user picks their own.
const int kDefaultCustomAccent = 0xFF2B7FFF;

/// App-wide visual preferences: AMOLED theme, accent colour and font scale.
/// [BColor] reads this controller, so a change rebuilds MaterialApp with the
/// new palette.
class ThemeController extends ChangeNotifier {
  ThemeController();

  static final ThemeController instance = ThemeController();

  static const _kAmoled = 'theme_amoled_v1';
  static const _kAccent = 'theme_accent_v1';
  static const _kAccentCustom = 'theme_accent_custom_v1';
  static const _kFontScale = 'theme_font_scale_v1';

  bool _amoled = false;
  String _accent = 'blue';
  int _customColor = kDefaultCustomAccent;
  double _fontScale = 1.0;

  bool get amoled => _amoled;
  String get accent => _accent;
  double get fontScale => _fontScale;

  /// Whether the custom slot is the active accent.
  bool get usesCustomAccent => _accent == kCustomAccentId;

  /// The user-defined accent colour (kept even while a preset is active).
  Color get customColor => Color(_customColor);

  Color get accentColor {
    if (_accent == kCustomAccentId) return Color(_customColor);
    final c = kAccentChoices.where((x) => x.id == _accent).firstOrNull;
    return Color(c?.color ?? kAccentChoices.first.color);
  }

  Future<void> load(SharedPreferences prefs) async {
    _amoled = prefs.getBool(_kAmoled) ?? false;
    _customColor = prefs.getInt(_kAccentCustom) ?? kDefaultCustomAccent;
    final a = prefs.getString(_kAccent) ?? 'blue';
    _accent = (a == kCustomAccentId || kAccentChoices.any((x) => x.id == a)) ? a : 'blue';
    final s = prefs.getDouble(_kFontScale) ?? 1.0;
    _fontScale = s.clamp(0.85, 1.35).toDouble();
    notifyListeners();
  }

  Future<void> setAmoled(SharedPreferences prefs, bool value) async {
    if (_amoled == value) return;
    _amoled = value;
    await prefs.setBool(_kAmoled, value);
    notifyListeners();
  }

  Future<void> setAccent(SharedPreferences prefs, String value) async {
    if (value == kCustomAccentId) return;
    if (!kAccentChoices.any((x) => x.id == value) || _accent == value) return;
    _accent = value;
    await prefs.setString(_kAccent, value);
    notifyListeners();
  }

  /// Picks the custom slot and remembers [color] as its value.
  Future<void> setCustomAccent(SharedPreferences prefs, Color color) async {
    final v = color.toARGB32();
    if (_accent == kCustomAccentId && _customColor == v) return;
    _customColor = v;
    _accent = kCustomAccentId;
    await prefs.setInt(_kAccentCustom, v);
    await prefs.setString(_kAccent, kCustomAccentId);
    notifyListeners();
  }

  Future<void> setFontScale(SharedPreferences prefs, double value) async {
    final v = value.clamp(0.85, 1.35).toDouble();
    if ((_fontScale - v).abs() < 0.001) return;
    _fontScale = v;
    await prefs.setDouble(_kFontScale, v);
    notifyListeners();
  }

  /// Test hook: reset to defaults without touching SharedPreferences.
  @visibleForTesting
  void resetForTests() {
    _amoled = false;
    _accent = 'blue';
    _customColor = kDefaultCustomAccent;
    _fontScale = 1.0;
    notifyListeners();
  }
}
