import 'package:flutter/material.dart';

import 'l10n.dart';
import 'theme_controller.dart';

/// Palette tuned to look at home next to desktop agent harnesses.
///
/// The values are getters on [ThemeController], so Settings → Appearance can
/// switch to a true-black AMOLED palette or another accent colour and every
/// screen follows without a restart.
abstract final class BColor {
  static bool get _amoled => ThemeController.instance.amoled;
  static Color get _accent => ThemeController.instance.accentColor;

  static Color get bg => _amoled ? const Color(0xFF000000) : const Color(0xFF14191D);
  static Color get panel => _amoled ? const Color(0xFF0B0D10) : const Color(0xFF1B2024);
  static Color get panelHi => _amoled ? const Color(0xFF15181C) : const Color(0xFF252C31);
  static Color get bubble => _amoled ? const Color(0xFF101214) : const Color(0xFF22272A);
  static Color get chip => _amoled ? const Color(0xFF1A1D21) : const Color(0xFF2C343A);
  static Color get border => _amoled ? const Color(0xFF1B1F23) : const Color(0xFF2A3238);
  static Color get borderHi => _amoled ? const Color(0xFF2A3036) : const Color(0xFF3B464E);
  static Color get text => const Color(0xFFE7EBEE);
  static Color get dim => const Color(0xFF98A3AB);
  static Color get muted => const Color(0xFF68747D);
  static Color get accent => _accent;
  static Color get accentSoft => Color.lerp(_accent, _amoled ? Colors.black : const Color(0xFF14191D), 0.72)!;
  static Color get amber => const Color(0xFFF5A524);
  static Color get red => const Color(0xFFE5484D);
  static Color get redSoft => const Color(0xFF341B1D);
  static Color get green => const Color(0xFF46A758);
  static Color get codeBg => _amoled ? const Color(0xFF000000) : const Color(0xFF0F1316);
  static Color get link => Color.lerp(_accent, Colors.white, 0.38)!;
}

/// Syntax colours for the built-in code block highlighter.
abstract final class CodeColor {
  static const base = Color(0xFFD3DCE3);
  static const keyword = Color(0xFFC792EA);
  static const string = Color(0xFFC3E88D);
  static const comment = Color(0xFF68747D);
  static const number = Color(0xFFF78C6C);
  static const type = Color(0xFF82AAFF);
  static const punct = Color(0xFF89DDFF);
  static const added = Color(0xFF7FD88F);
  static const removed = Color(0xFFFF8A8C);
}

ThemeData buildAppTheme() {
  final accent = BColor.accent;
  final scheme = ColorScheme.dark(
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
    brightness: Brightness.dark,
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
