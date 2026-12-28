import 'package:flutter/material.dart';

import '../../theme.dart';

/// The phone's palette with desktop controls: 38 px buttons, tighter inputs,
/// 9 px control radius and a floating snackbar of fixed width.
ThemeData buildDesktopTheme() {
  final base = buildAppTheme();
  final accent = BColor.accent;
  return base.copyWith(
    visualDensity: VisualDensity.standard,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: BColor.panelHi,
        disabledForegroundColor: BColor.muted,
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: BColor.text,
        side: BorderSide(color: BColor.borderHi),
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: BColor.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: accent, width: 1.4),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: BColor.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: BColor.border),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: BColor.panelHi,
      contentTextStyle: TextStyle(color: BColor.text, fontSize: 13),
      behavior: SnackBarBehavior.floating,
      width: 440,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: BColor.borderHi),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BColor.borderHi),
      ),
      textStyle: TextStyle(color: BColor.text, fontSize: 12),
    ),
    dividerTheme: DividerThemeData(color: BColor.border, thickness: 1, space: 1),
  );
}
