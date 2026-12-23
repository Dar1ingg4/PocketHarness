import 'package:flutter/material.dart';

import 'l10n.dart';

/// Dark palette tuned to look at home next to desktop agent harnesses.
abstract final class BColor {
  static const bg = Color(0xFF14191D);
  static const panel = Color(0xFF1B2024);
  static const panelHi = Color(0xFF252C31);
  static const bubble = Color(0xFF22272A);
  static const chip = Color(0xFF2C343A);
  static const border = Color(0xFF2A3238);
  static const borderHi = Color(0xFF3B464E);
  static const text = Color(0xFFE7EBEE);
  static const dim = Color(0xFF98A3AB);
  static const muted = Color(0xFF68747D);
  static const accent = Color(0xFF2B7FFF);
  static const accentSoft = Color(0xFF1C3A63);
  static const amber = Color(0xFFF5A524);
  static const red = Color(0xFFE5484D);
  static const redSoft = Color(0xFF341B1D);
  static const green = Color(0xFF46A758);
  static const codeBg = Color(0xFF0F1316);
  static const link = Color(0xFF6BA6FF);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: BColor.accent,
    onPrimary: Colors.white,
    secondary: BColor.accent,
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
    appBarTheme: const AppBarTheme(
      backgroundColor: BColor.bg,
      foregroundColor: BColor.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text),
    ),
    dividerTheme: const DividerThemeData(color: BColor.border, thickness: 1, space: 1),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: BColor.accent,
      selectionColor: Color(0x552B7FFF),
      selectionHandleColor: BColor.accent,
    ),
    iconTheme: const IconThemeData(color: BColor.dim),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: BColor.panelHi,
      contentTextStyle: TextStyle(color: BColor.text),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: BColor.accent),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: BColor.panel,
      hintStyle: const TextStyle(color: BColor.muted),
      labelStyle: const TextStyle(color: BColor.dim),
      floatingLabelStyle: const TextStyle(color: BColor.dim),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: BColor.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: BColor.accent),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: BColor.accent,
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
        side: const BorderSide(color: BColor.borderHi),
        minimumSize: const Size.fromHeight(46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: BColor.accent),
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
