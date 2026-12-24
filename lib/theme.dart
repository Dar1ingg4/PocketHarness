import 'package:flutter/material.dart';

import 'l10n.dart';
import 'theme_controller.dart';

/// Palette tuned to look at home next to desktop agent harnesses.
///
/// The values are getters on [ThemeController], so Settings → Appearance can
/// switch between the dark, AMOLED, light and custom themes, another accent
/// colour or another text colour and every screen follows without a restart.
abstract final class BColor {
  static ThemeController get _tc => ThemeController.instance;
  static bool get isLight => _tc.isLight;
  static bool get _custom => _tc.theme == 'custom';
  static bool get _amoled => _tc.amoled && !isLight && !_custom;
  static Color get _accent => _tc.accentColor;
  static Color get _cbg => _tc.customBg;
  static Color get _cpanel => _tc.customPanel;
  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  /// Whether the text colour is the theme default (so dim/muted stay tuned).
  static bool get _textIsDefault => _tc.textColor.toARGB32() == _tc.defaultTextColor.toARGB32();

  static Color get bg {
    if (_custom) return _cbg;
    if (isLight) return const Color(0xFFF4F6F8);
    return _amoled ? const Color(0xFF000000) : const Color(0xFF14191D);
  }

  static Color get panel {
    if (_custom) return _cpanel;
    if (isLight) return const Color(0xFFFFFFFF);
    return _amoled ? const Color(0xFF0B0D10) : const Color(0xFF1B2024);
  }

  static Color get panelHi {
    if (_custom) return _mix(panel, text, 0.07);
    if (isLight) return const Color(0xFFECEFF2);
    return _amoled ? const Color(0xFF15181C) : const Color(0xFF252C31);
  }

  static Color get bubble {
    if (_custom) return _mix(panel, text, 0.04);
    if (isLight) return const Color(0xFFE8EDF1);
    return _amoled ? const Color(0xFF101214) : const Color(0xFF22272A);
  }

  static Color get chip {
    if (_custom) return _mix(panel, text, 0.12);
    if (isLight) return const Color(0xFFE2E8ED);
    return _amoled ? const Color(0xFF1A1D21) : const Color(0xFF2C343A);
  }

  static Color get border {
    if (_custom) return _mix(bg, text, 0.12);
    if (isLight) return const Color(0xFFD7DEE4);
    return _amoled ? const Color(0xFF1B1F23) : const Color(0xFF2A3238);
  }

  static Color get borderHi {
    if (_custom) return _mix(bg, text, 0.22);
    if (isLight) return const Color(0xFFBAC5CE);
    return _amoled ? const Color(0xFF2A3036) : const Color(0xFF3B464E);
  }

  static Color get text => _tc.textColor;

  static Color get dim {
    if (_custom || !_textIsDefault) return _mix(text, bg, 0.36);
    return isLight ? const Color(0xFF5A6672) : const Color(0xFF98A3AB);
  }

  static Color get muted {
    if (_custom || !_textIsDefault) return _mix(text, bg, 0.56);
    return isLight ? const Color(0xFF87929C) : const Color(0xFF68747D);
  }

  static Color get accent => _accent;
  static Color get accentSoft => Color.lerp(_accent, bg, isLight ? 0.84 : 0.72)!;
  static Color get amber => isLight ? const Color(0xFFB4690E) : const Color(0xFFF5A524);
  static Color get red => isLight ? const Color(0xFFD93A3F) : const Color(0xFFE5484D);
  static Color get redSoft => _custom ? _mix(bg, red, 0.16) : (isLight ? const Color(0xFFFBE5E5) : const Color(0xFF341B1D));
  static Color get green => isLight ? const Color(0xFF2E8B4A) : const Color(0xFF46A758);
  static Color get codeBg {
    if (_custom) return _mix(bg, isLight ? Colors.white : Colors.black, 0.35);
    if (isLight) return const Color(0xFFF0F2F4);
    return _amoled ? const Color(0xFF000000) : const Color(0xFF0F1316);
  }

  static Color get link => isLight ? Color.lerp(_accent, Colors.black, 0.12)! : Color.lerp(_accent, Colors.white, 0.38)!;

  /// Error copy on error cards (tuned for contrast on [bg]/[redSoft]).
  static Color get errorText => isLight ? const Color(0xFFB4232A) : const Color(0xFFFFB3B5);

  /// Added-line / success copy (diffs, approvals).
  static Color get successText => isLight ? const Color(0xFF1A7F37) : const Color(0xFF9FE4AC);
}

/// Syntax colours for the built-in code block highlighter (light and dark).
abstract final class CodeColor {
  static bool get _light => BColor.isLight;
  static Color get base => _light ? const Color(0xFF24292F) : const Color(0xFFD3DCE3);
  static Color get keyword => _light ? const Color(0xFF8250DF) : const Color(0xFFC792EA);
  static Color get string => _light ? const Color(0xFF0A3069) : const Color(0xFFC3E88D);
  static Color get comment => _light ? const Color(0xFF6E7781) : const Color(0xFF68747D);
  static Color get number => _light ? const Color(0xFF953800) : const Color(0xFFF78C6C);
  static Color get type => _light ? const Color(0xFF0550AE) : const Color(0xFF82AAFF);
  static Color get punct => _light ? const Color(0xFF116329) : const Color(0xFF89DDFF);
  static Color get added => _light ? const Color(0xFF1A7F37) : const Color(0xFF7FD88F);
  static Color get removed => _light ? const Color(0xFFCF222E) : const Color(0xFFFF8A8C);
}

/// Colours of a theme card preview (no side effects on the active palette).
class ThemePreview {
  const ThemePreview({required this.bg, required this.panel, required this.text, required this.dim});
  final Color bg;
  final Color panel;
  final Color text;
  final Color dim;
}

/// Preview colours for one of [kThemeChoices] as if it were active.
ThemePreview themePreviewFor(String mode) {
  const light = ThemePreview(
    bg: Color(0xFFF4F6F8),
    panel: Color(0xFFFFFFFF),
    text: Color(0xFF172026),
    dim: Color(0xFF87929C),
  );
  const dark = ThemePreview(
    bg: Color(0xFF14191D),
    panel: Color(0xFF1B2024),
    text: Color(0xFFE7EBEE),
    dim: Color(0xFF68747D),
  );
  final tc = ThemeController.instance;
  switch (mode) {
    case 'light':
      return light;
    case 'custom':
      final bg = tc.customBg;
      final panel = tc.customPanel;
      final isLight = bg.computeLuminance() > 0.45;
      final preset = kTextChoices.where((x) => x.id == tc.textColorId).firstOrNull;
      final text = tc.usesCustomText
          ? tc.customTextColor
          : (preset != null && preset.color != 0
              ? Color(preset.color)
              : (isLight ? const Color(0xFF172026) : const Color(0xFFE7EBEE)));
      return ThemePreview(bg: bg, panel: panel, text: text, dim: Color.lerp(text, bg, 0.5)!);
    case 'system':
      return tc.systemLight ? light : dark;
    default:
      return dark;
  }
}

ThemeData buildAppTheme() {
  final accent = BColor.accent;
  final light = BColor.isLight;
  final scheme = light
      ? ColorScheme.light(
          primary: accent,
          onPrimary: Colors.white,
          secondary: accent,
          surface: BColor.bg,
          onSurface: BColor.text,
          error: BColor.red,
          onError: Colors.white,
        )
      : ColorScheme.dark(
          primary: accent,
          onPrimary: Colors.white,
          secondary: accent,
          surface: BColor.bg,
          onSurface: BColor.text,
          error: BColor.red,
          onError: Colors.white,
        );

  return ThemeData(
    useMaterial3: true,
    brightness: light ? Brightness.light : Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: BColor.bg,
    canvasColor: BColor.bg,
    appBarTheme: AppBarTheme(
      backgroundColor: BColor.bg,
      foregroundColor: BColor.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text),
    ),
    dividerTheme: DividerThemeData(color: BColor.border, thickness: 1, space: 1),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: accent,
      selectionColor: accent.withValues(alpha: 0.34),
      selectionHandleColor: accent,
    ),
    iconTheme: IconThemeData(color: BColor.dim),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: BColor.panelHi,
      contentTextStyle: TextStyle(color: BColor.text),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: BColor.panel,
      hintStyle: TextStyle(color: BColor.muted),
      labelStyle: TextStyle(color: BColor.dim),
      floatingLabelStyle: TextStyle(color: BColor.dim),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: BColor.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: BColor.panelHi,
        disabledForegroundColor: BColor.muted,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: BColor.text,
        side: BorderSide(color: BColor.borderHi),
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: accent),
    ),
  );
}

String formatTokens(int? n) {
  if (n == null) return '–';
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}

String formatAgo(int? ms) {
  if (ms == null || ms <= 0) return '';
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inSeconds < 60) return L10n.t('now');
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  final dt = DateTime.fromMillisecondsSinceEpoch(ms);
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${L10n.t(months[dt.month - 1])} ${dt.day}';
}

String formatDuration(double? ms) {
  if (ms == null) return '';
  final s = ms / 1000;
  if (s < 60) return '${s.toStringAsFixed(s < 10 ? 1 : 0)}s';
  final m = s ~/ 60;
  final r = (s % 60).round();
  return '${m}m ${r}s';
}

String formatBytes(int? n) {
  if (n == null) return '';
  if (n < 1024) return '$n B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  return '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
}
