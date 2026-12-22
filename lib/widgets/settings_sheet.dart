import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_settings.dart';
import '../notification_center.dart';
import '../notifications.dart';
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
        final notificationsOn = AppSettings.notificationsEnabled(prefs);
        final onlyBackground = AppSettings.notifyOnlyInBackground(prefs);
        final backgroundConnection = AppSettings.backgroundConnection(prefs);

        Future<void> apply(Future<void> Function() save) async {
          await save();
          if (ctx.mounted) setSheetState(() {});
          NotificationCenter.current?.applySettingsChanged();
          onChanged?.call();
        }

        Widget switchTile({
          required Key key,
          required bool value,
          required Future<void> Function(bool) onSave,
          required String title,
          required String subtitle,
          bool enabled = true,
        }) {
          return SwitchListTile(
            key: key,
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: BColor.accent,
            onChanged: enabled ? (v) => apply(() => onSave(v)) : null,
            title: Text(
              title,
              style: TextStyle(fontSize: 14.5, color: enabled ? BColor.text : BColor.muted),
            ),
            subtitle: Text(
              subtitle,
              style: const TextStyle(fontSize: 12, height: 1.45, color: BColor.dim),
            ),
          );
        }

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
                switchTile(
                  key: const ValueKey('settings-auto-reconnect'),
                  value: auto,
                  onSave: (v) => AppSettings.setAutoReconnectAfterStop(prefs, v),
                  title: 'Auto-reconnect after Stop on the PC',
                  subtitle: 'Off: after the PC stops remote control and keeps this device remembered (✕), '
                      'PocketHarness stays disconnected until you tap Reconnect. '
                      'On: it signs back in by itself when the PC lets it.',
                ),
                const _SectionLabel('Notifications'),
                switchTile(
                  key: const ValueKey('settings-notifications'),
                  value: notificationsOn,
                  onSave: (v) => AppSettings.setNotificationsEnabled(prefs, v),
                  title: 'Agent notifications',
                  subtitle: 'Local alerts on this phone: the agent is working, needs approval, finished or failed.',
                ),
                switchTile(
                  key: const ValueKey('settings-notify-working'),
                  value: AppSettings.notifyWorking(prefs),
                  enabled: notificationsOn,
                  onSave: (v) => AppSettings.setNotifyWorking(prefs, v),
                  title: 'Agent is working',
                  subtitle: 'Shown while a turn runs in the background, with a Stop button.',
                ),
                switchTile(
                  key: const ValueKey('settings-notify-approval'),
                  value: AppSettings.notifyApproval(prefs),
                  enabled: notificationsOn,
                  onSave: (v) => AppSettings.setNotifyApproval(prefs, v),
                  title: 'Approval needed',
                  subtitle: 'The approval choices (Approve / Deny) become notification buttons.',
                ),
                switchTile(
                  key: const ValueKey('settings-notify-finished'),
                  value: AppSettings.notifyFinished(prefs),
                  enabled: notificationsOn,
                  onSave: (v) => AppSettings.setNotifyFinished(prefs, v),
                  title: 'Agent finished',
                  subtitle: 'Finished, stopped or hit an error. Tap the alert to open the chat.',
                ),
                switchTile(
                  key: const ValueKey('settings-notify-background-only'),
                  value: onlyBackground,
                  enabled: notificationsOn,
                  onSave: (v) => AppSettings.setNotifyOnlyInBackground(prefs, v),
                  title: 'Only when the app is in the background',
                  subtitle: 'Off: alerts also arrive while you are looking at PocketHarness.',
                ),
                if (notificationsOn) const _NotificationTools(),
                const _SectionLabel('Background connection'),
                switchTile(
                  key: const ValueKey('settings-background-connection'),
                  value: backgroundConnection,
                  onSave: (v) => AppSettings.setBackgroundConnection(prefs, v),
                  title: 'Keep the connection alive in the background',
                  subtitle: 'Android shows an ongoing "Connected to <PC>" notification (low importance) '
                      'and keeps live updates and alerts coming while the app is not on screen. '
                      'Off: the connection may pause when you leave the app.',
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 2),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(fontSize: 11, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: BColor.dim),
      ),
    );
  }
}

/// System notification permission status + a test alert.
class _NotificationTools extends StatefulWidget {
  const _NotificationTools();

  @override
  State<_NotificationTools> createState() => _NotificationToolsState();
}

class _NotificationToolsState extends State<_NotificationTools> {
  bool? _granted;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final g = await PhNotifications.instance.hasPermission();
    if (mounted) setState(() => _granted = g);
  }

  Future<void> _allow() async {
    var ok = await PhNotifications.instance.requestPermission();
    if (!ok) ok = await PhNotifications.instance.hasPermission();
    if (!ok) await PhNotifications.instance.openSettings();
    await _load();
  }

  Future<void> _test() async {
    final ok = await PhNotifications.instance.show(
      id: kTestNotificationId,
      title: 'PocketHarness',
      body: 'Notifications work — alerts from your agent will appear here.',
      payload: const {'kind': 'test'},
    );
    if (!ok) await _allow();
  }

  @override
  Widget build(BuildContext context) {
    final granted = _granted;
    if (granted == null) return const SizedBox.shrink();
    if (granted) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 4, 2),
        child: Row(
          children: [
            const Icon(Icons.notifications_active_outlined, size: 18, color: BColor.green),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'System notifications are allowed',
                style: TextStyle(fontSize: 12.5, color: BColor.dim),
              ),
            ),
            TextButton(
              key: const ValueKey('settings-test-notification'),
              onPressed: _test,
              child: const Text('Test'),
            ),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BColor.amber.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_off_outlined, size: 18, color: BColor.amber),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Android blocks notifications for PocketHarness, so alerts cannot appear yet.',
              style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.text),
            ),
          ),
          TextButton(
            key: const ValueKey('settings-allow-notifications'),
            onPressed: _allow,
            child: const Text('Allow'),
          ),
        ],
      ),
    );
  }
}
