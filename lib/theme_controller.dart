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

/// Text colours offered in Settings → Appearance.
///
/// `default` follows the active theme (light text on dark, dark text on
/// light); the rest are fixed tints, and `custom` is the user-defined slot.
class TextColorChoice {
  const TextColorChoice(this.id, this.label, this.color);
  final String id;
  final String label;

  /// 0 means "follow the theme".
  final int color;
}

const List<TextColorChoice> kTextChoices = [
  TextColorChoice('default', 'Default', 0),
  TextColorChoice('white', 'White', 0xFFFFFFFF),
  TextColorChoice('soft', 'Soft grey', 0xFFC2CCD4),
  TextColorChoice('warm', 'Warm', 0xFFF1E7D3),
  TextColorChoice('blue', 'Blue tint', 0xFFD3E3FF),
  TextColorChoice('pink', 'Pink tint', 0xFFF7D9E6),
];

/// Id of the user-defined text colour slot (see [ThemeController.setCustomText]).
const String kCustomTextId = 'custom';

/// Starting colour of the custom text slot.
const int kDefaultCustomText = 0xFFE7EBEE;

/// App themes offered in Settings → Appearance.
/// `system` follows the phone's light/dark setting, `custom` uses the colours
/// picked in the custom theme dialog.
const List<String> kThemeChoices = ['system', 'light', 'dark', 'custom'];

/// Starting colours of the custom theme before the user picks their own.
const int kDefaultCustomBg = 0xFF14191D;
const int kDefaultCustomPanel = 0xFF1B2024;

/// App-wide visual preferences: theme (system / light / dark / custom),
/// AMOLED black, accent colour, text colour and font scale. [BColor] reads
/// this controller, so a change rebuilds MaterialApp with the new palette.
class ThemeController extends ChangeNotifier {
  ThemeController();

  static final ThemeController instance = ThemeController();

  static const _kAmoled = 'theme_amoled_v1';
  static const _kAccent = 'theme_accent_v1';
  static const _kAccentCustom = 'theme_accent_custom_v1';
  static const _kFontScale = 'theme_font_scale_v1';
  static const _kTheme = 'theme_mode_v1';
  static const _kCustomBg = 'theme_custom_bg_v1';
  static const _kCustomPanel = 'theme_custom_panel_v1';
  static const _kText = 'theme_text_v1';
  static const _kTextCustom = 'theme_text_custom_v1';

  bool _amoled = false;
  String _accent = 'blue';
  int _customColor = kDefaultCustomAccent;
  double _fontScale = 1.0;
  String _theme = 'dark';
  bool _systemLight = false;
  int _customBg = kDefaultCustomBg;
  int _customPanel = kDefaultCustomPanel;
  String _textColor = 'default';
  int _customTextColor = kDefaultCustomText;

  bool get amoled => _amoled;
  String get accent => _accent;
  double get fontScale => _fontScale;

  /// 'system' | 'light' | 'dark' | 'custom'.
  String get theme => _theme;

  /// Whether the phone (system) is currently in light mode.
  bool get systemLight => _systemLight;

  /// Effective brightness after resolving 'system' and 'custom'.
  bool get isLight {
    switch (_theme) {
      case 'light':
        return true;
      case 'custom':
        return Color(_customBg).computeLuminance() > 0.45;
      case 'system':
        return _systemLight;
      default:
        return false;
    }
  }

  /// Whether the custom slot is the active accent.
  bool get usesCustomAccent => _accent == kCustomAccentId;

  /// The user-defined accent colour (kept even while a preset is active).
  Color get customColor => Color(_customColor);

  Color get accentColor {
    if (_accent == kCustomAccentId) return Color(_customColor);
    final c = kAccentChoices.where((x) => x.id == _accent).firstOrNull;
    return Color(c?.color ?? kAccentChoices.first.color);
  }

  /// Raw text colour setting: 'default', a preset id or 'custom'.
  String get textColorId => _textColor;

  /// Whether the custom slot is the active text colour.
  bool get usesCustomText => _textColor == kCustomTextId;

  /// The user-defined text colour (kept even while a preset is active).
  Color get customTextColor => Color(_customTextColor);

  /// Theme-default text colour before the text colour setting is applied.
  Color get defaultTextColor => isLight ? const Color(0xFF172026) : const Color(0xFFE7EBEE);

  /// Effective text colour: the custom slot, a preset, or the theme default.
  Color get textColor {
    if (_textColor == kCustomTextId) return Color(_customTextColor);
    final c = kTextChoices.where((x) => x.id == _textColor).firstOrNull;
    if (c != null && c.color != 0) return Color(c.color);
    return defaultTextColor;
  }

  /// Background of the custom theme.
  Color get customBg => Color(_customBg);

  /// Panel/surface colour of the custom theme.
  Color get customPanel => Color(_customPanel);

  Future<void> load(SharedPreferences prefs) async {
    _amoled = prefs.getBool(_kAmoled) ?? false;
    _customColor = prefs.getInt(_kAccentCustom) ?? kDefaultCustomAccent;
    final a = prefs.getString(_kAccent) ?? 'blue';
    _accent = (a == kCustomAccentId || kAccentChoices.any((x) => x.id == a)) ? a : 'blue';
    final s = prefs.getDouble(_kFontScale) ?? 1.0;
    _fontScale = s.clamp(0.85, 1.35).toDouble();
    final t = prefs.getString(_kTheme) ?? 'dark';
    _theme = kThemeChoices.contains(t) ? t : 'dark';
    _customBg = prefs.getInt(_kCustomBg) ?? kDefaultCustomBg;
    _customPanel = prefs.getInt(_kCustomPanel) ?? kDefaultCustomPanel;
    final tc = prefs.getString(_kText) ?? 'default';
    _textColor = (tc == kCustomTextId || kTextChoices.any((x) => x.id == tc)) ? tc : 'default';
    _customTextColor = prefs.getInt(_kTextCustom) ?? kDefaultCustomText;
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

  /// Switches the theme: 'system', 'light', 'dark' or 'custom'.
  Future<void> setTheme(SharedPreferences prefs, String value) async {
    if (!kThemeChoices.contains(value) || _theme == value) return;
    _theme = value;
    await prefs.setString(_kTheme, value);
    notifyListeners();
  }

  /// Saves the custom theme colours and switches to the custom theme.
  Future<void> setCustomTheme(
    SharedPreferences prefs, {
    required Color bg,
    required Color panel,
    Color? customText,
  }) async {
    _theme = 'custom';
    _customBg = bg.toARGB32();
    _customPanel = panel.toARGB32();
    await prefs.setString(_kTheme, 'custom');
    await prefs.setInt(_kCustomBg, _customBg);
    await prefs.setInt(_kCustomPanel, _customPanel);
    if (customText != null) {
      _customTextColor = customText.toARGB32();
      _textColor = kCustomTextId;
      await prefs.setInt(_kTextCustom, _customTextColor);
      await prefs.setString(_kText, kCustomTextId);
    }
    notifyListeners();
  }

  /// Selects one of the preset text colours (use [setCustomText] for the slot).
  Future<void> setTextColor(SharedPreferences prefs, String value) async {
    if (value == kCustomTextId) return;
    if (!kTextChoices.any((x) => x.id == value) || _textColor == value) return;
    _textColor = value;
    await prefs.setString(_kText, value);
    notifyListeners();
  }

  /// Picks the custom text colour slot and remembers [color] as its value.
  Future<void> setCustomText(SharedPreferences prefs, Color color) async {
    final v = color.toARGB32();
    if (_textColor == kCustomTextId && _customTextColor == v) return;
    _customTextColor = v;
    _textColor = kCustomTextId;
    await prefs.setInt(_kTextCustom, v);
    await prefs.setString(_kText, kCustomTextId);
    notifyListeners();
  }

  /// Called by the app when the phone switches between light and dark mode.
  void setSystemBrightness(bool light) {
    if (_systemLight == light) return;
    _systemLight = light;
    if (_theme == 'system') notifyListeners();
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
    _theme = 'dark';
    _systemLight = false;
    _customBg = kDefaultCustomBg;
    _customPanel = kDefaultCustomPanel;
    _textColor = 'default';
    _customTextColor = kDefaultCustomText;
    notifyListeners();
  }
}
