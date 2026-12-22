import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_settings.dart';
import '../theme.dart';

/// App settings sheet opened from the left drawer.
Future<void> showAppSettingsSheet(
  BuildContext context, {
  required SharedPreferences prefs,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: BColor.panel,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final auto = AppSettings.autoReconnectAfterStop(prefs);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(10, 0, 10, 6),
                  child: Text('Settings', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                ),
                SwitchListTile(
                  key: const ValueKey('settings-auto-reconnect'),
                  value: auto,
                  activeThumbColor: Colors.white,
                  activeTrackColor: BColor.accent,
                  onChanged: (v) async {
                    await AppSettings.setAutoReconnectAfterStop(prefs, v);
                    if (ctx.mounted) setSheetState(() {});
                    onChanged?.call();
                  },
                  title: const Text(
                    'Auto-reconnect after Stop on the PC',
                    style: TextStyle(fontSize: 14.5, color: BColor.text),
                  ),
                  subtitle: const Text(
                    'Off: after the PC stops remote control and keeps this device remembered (✕), '
                    'PocketHarness stays disconnected until you tap Reconnect. '
                    'On: it signs back in by itself when the PC lets it.',
                    style: TextStyle(fontSize: 12, height: 1.45, color: BColor.dim),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
