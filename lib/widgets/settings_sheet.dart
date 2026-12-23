import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_settings.dart';
import '../notification_center.dart';
import '../notifications.dart';
import '../quick_phrases.dart';
import '../theme.dart';
import '../theme_controller.dart';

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
              style: TextStyle(fontSize: 12, height: 1.45, color: BColor.dim),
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
                const _SectionLabel('Language'),
                _LanguageTile(
                  prefs: prefs,
                  onChanged: () {
                    if (ctx.mounted) setSheetState(() {});
                    onChanged?.call();
                  },
                ),
                const _SectionLabel('Appearance'),
                switchTile(
                  key: const ValueKey('settings-amoled'),
                  value: ThemeController.instance.amoled,
                  onSave: (v) => ThemeController.instance.setAmoled(prefs, v),
                  title: 'AMOLED black',
                  subtitle: 'True-black background for OLED screens (saves battery in the dark).',
                ),
                _AccentPicker(
                  prefs: prefs,
                  onChanged: () => setSheetState(() {}),
                ),
                _FontScaleTile(
                  prefs: prefs,
                  onChanged: () => setSheetState(() {}),
                ),
                const _SectionLabel('Security'),
                switchTile(
                  key: const ValueKey('settings-app-lock'),
                  value: AppSettings.appLockEnabled(prefs),
                  onSave: (v) => AppSettings.setAppLockEnabled(prefs, v),
                  title: 'App lock',
                  subtitle: 'Ask for your fingerprint, face or screen PIN when PocketHarness opens or returns '
                      'from the background. Uses the phone screen lock — no separate password to remember.',
                ),
                if (AppSettings.appLockEnabled(prefs))
                  _LockTimeoutTile(
                    prefs: prefs,
                    onChanged: () => setSheetState(() {}),
                  ),
                switchTile(
                  key: const ValueKey('settings-hide-notification-text'),
                  value: AppSettings.hideNotificationText(prefs),
                  onSave: (v) => AppSettings.setHideNotificationText(prefs, v),
                  title: 'Hide notification text on the lock screen',
                  subtitle: 'Notification cards show no chat titles or approval details while the phone is locked.',
                ),
                const _SectionLabel('Connection'),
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
                const _SectionLabel('Quick phrases'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                  child: Text(
                    'Shown as chips above the message field — tap one to insert it into the message.',
                    style: TextStyle(fontSize: 12, height: 1.4, color: BColor.dim),
                  ),
                ),
                _QuickPhrasesEditor(
                  prefs: prefs,
                  onChanged: () => setSheetState(() {}),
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
        tr(context, text).toUpperCase(),
        style: TextStyle(fontSize: 11, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: BColor.dim),
      ),
    );
  }
}

/// UI language picker: System (follows the phone) or one of the bundled languages.
class _LanguageTile extends StatelessWidget {
  const _LanguageTile({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  Future<void> _pick(BuildContext context) async {
    final current = L10n.preference;
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr(ctx, 'Language'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        children: [
          for (final entry in L10n.nativeNames.entries)
            SimpleDialogOption(
              key: ValueKey('language-${entry.key}'),
              onPressed: () => Navigator.of(ctx).pop(entry.key),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    entry.key == current ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    size: 18,
                    color: entry.key == current ? BColor.accent : BColor.dim,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    entry.key == 'system' ? tr(ctx, 'System') : entry.value,
                    style: TextStyle(fontSize: 14.5, color: BColor.text),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen == null || chosen == current) return;
    await L10n.setPreference(prefs, chosen);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final pref = L10n.preference;
    final resolved = L10n.resolve(pref);
    final label = pref == 'system'
        ? '${tr(context, 'System')} · ${L10n.nativeNames[resolved] ?? 'English'}'
        : (L10n.nativeNames[resolved] ?? resolved);
    return ListTile(
      key: const ValueKey('settings-language'),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      leading: Icon(Icons.language_rounded, size: 20, color: BColor.dim),
      title: Text('Language', style: TextStyle(fontSize: 14.5, color: BColor.text)),
      subtitle: Text(label, style: TextStyle(fontSize: 12, color: BColor.dim)),
      trailing: Icon(Icons.chevron_right_rounded, size: 20, color: BColor.dim),
      onTap: () => _pick(context),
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
            Icon(Icons.notifications_active_outlined, size: 18, color: BColor.green),
            const SizedBox(width: 8),
            Expanded(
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
          Icon(Icons.notifications_off_outlined, size: 18, color: BColor.amber),
          const SizedBox(width: 8),
          Expanded(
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

/// Accent colour swatches (Settings → Appearance).
class _AccentPicker extends StatelessWidget {
  const _AccentPicker({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final current = ThemeController.instance.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Accent colour', style: TextStyle(fontSize: 14.5, color: BColor.text)),
          const SizedBox(height: 2),
          Text('Buttons, links, selection and indicators.', style: TextStyle(fontSize: 12, color: BColor.dim)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final a in kAccentChoices)
                Semantics(
                  label: a.label,
                  selected: a.id == current,
                  button: true,
                  child: InkWell(
                    key: ValueKey('accent-${a.id}'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await ThemeController.instance.setAccent(prefs, a.id);
                      onChanged();
                    },
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Color(a.color),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: a.id == current ? Colors.white : BColor.borderHi,
                          width: a.id == current ? 2.5 : 1,
                        ),
                      ),
                      child: a.id == current ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// App-wide text size (0.85x – 1.35x on top of the system font scale).
class _FontScaleTile extends StatelessWidget {
  const _FontScaleTile({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scale = ThemeController.instance.fontScale;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Text size', style: TextStyle(fontSize: 14.5, color: BColor.text)),
              const Spacer(),
              Text('${(scale * 100).round()}%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.accent)),
              TextButton(
                key: const ValueKey('settings-font-reset'),
                onPressed: () async {
                  await ThemeController.instance.setFontScale(prefs, 1.0);
                  onChanged();
                },
                child: const Text('Reset'),
              ),
            ],
          ),
          Slider(
            key: const ValueKey('settings-font-scale'),
            value: scale.clamp(0.85, 1.35).toDouble(),
            min: 0.85,
            max: 1.35,
            divisions: 10,
            activeColor: BColor.accent,
            onChanged: (v) async {
              await ThemeController.instance.setFontScale(prefs, v);
              onChanged();
            },
          ),
        ],
      ),
    );
  }
}

/// Minutes of inactivity before the app lock asks again.
class _LockTimeoutTile extends StatelessWidget {
  const _LockTimeoutTile({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  static const _options = <int>[0, 1, 5, 15, 30, 60];

  @override
  Widget build(BuildContext context) {
    final current = AppSettings.appLockTimeoutMinutes(prefs);
    final value = _options.contains(current) ? current : 5;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lock again', style: TextStyle(fontSize: 14.5, color: BColor.text)),
                const SizedBox(height: 2),
                Text('How long the app may stay unlocked in the background.', style: TextStyle(fontSize: 12, color: BColor.dim)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          DropdownButton<int>(
            key: const ValueKey('settings-app-lock-timeout'),
            value: value,
            dropdownColor: BColor.panel,
            style: TextStyle(fontSize: 13, color: BColor.text),
            items: [
              for (final m in _options)
                DropdownMenuItem(value: m, child: Text(m == 0 ? 'Every time' : (m == 60 ? '1 hour' : '$m min'))),
            ],
            onChanged: (v) async {
              if (v == null) return;
              await AppSettings.setAppLockTimeoutMinutes(prefs, v);
              onChanged();
            },
          ),
        ],
      ),
    );
  }
}

/// Add / rename / remove quick phrases shown above the composer.
class _QuickPhrasesEditor extends StatefulWidget {
  const _QuickPhrasesEditor({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  @override
  State<_QuickPhrasesEditor> createState() => _QuickPhrasesEditorState();
}

class _QuickPhrasesEditorState extends State<_QuickPhrasesEditor> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final t = _ctrl.text.trim();
    if (t.isEmpty || _busy) return;
    setState(() => _busy = true);
    await QuickPhraseStore.add(widget.prefs, t);
    _ctrl.clear();
    if (mounted) setState(() => _busy = false);
    widget.onChanged();
  }

  Future<void> _rename(QuickPhrase p) async {
    final c = TextEditingController(text: p.text);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BColor.panel,
        title: const Text('Quick phrase', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(hintText: 'Phrase text'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(92, 42)),
            onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    c.dispose();
    if (res == null || res.isEmpty || !mounted) return;
    await QuickPhraseStore.update(widget.prefs, p.id, res);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final phrases = QuickPhraseStore.load(widget.prefs);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (phrases.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('No quick phrases yet', style: TextStyle(fontSize: 12.5, color: BColor.muted)),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in phrases)
                  InputChip(
                    key: ValueKey('quick-phrase-chip-${p.text}'),
                    label: Text(p.text, style: TextStyle(fontSize: 12.5, color: BColor.text)),
                    backgroundColor: BColor.panelHi,
                    side: BorderSide(color: BColor.borderHi),
                    deleteIcon: Icon(Icons.close_rounded, size: 15, color: BColor.dim),
                    onPressed: () => _rename(p),
                    onDeleted: () async {
                      await QuickPhraseStore.remove(widget.prefs, p.id);
                      widget.onChanged();
                    },
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('quick-phrase-input'),
                  controller: _ctrl,
                  maxLength: 120,
                  onSubmitted: (_) => _add(),
                  style: TextStyle(fontSize: 14, color: BColor.text),
                  decoration: InputDecoration(
                    hintText: 'Add a phrase…',
                    counterText: '',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('quick-phrase-add'),
                style: FilledButton.styleFrom(minimumSize: const Size(74, 40)),
                onPressed: _busy ? null : _add,
                child: const Text('Add'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
