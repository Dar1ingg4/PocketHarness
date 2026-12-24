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
    // Transparent surface: the background is painted by the content below, so
    // switching the theme in Appearance repaints the sheet together with the app.
    backgroundColor: Colors.transparent,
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

        return Material(
          color: BColor.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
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
                _ThemePicker(
                  prefs: prefs,
                  onChanged: () => setSheetState(() {}),
                ),
                if (!BColor.isLight)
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
                _TextColorPicker(
                  prefs: prefs,
                  onChanged: () => setSheetState(() {}),
                ),
                _FontScaleTile(
                  prefs: prefs,
                  onChanged: () => setSheetState(() {}),
                ),
                const _SectionLabel('Updates'),
                switchTile(
                  key: const ValueKey('settings-update-startup'),
                  value: AppSettings.updateCheckOnStartup(prefs),
                  onSave: (v) => AppSettings.setUpdateCheckOnStartup(prefs, v),
                  title: 'Check for updates automatically',
                  subtitle: 'Ask GitHub Releases when the app opens and every 4 hours while it runs, and '
                      'highlight new versions in the menu. Turn off to check only with the manual button.',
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

/// Theme cards (Settings → Appearance): System, Light, Dark and Custom, each
/// with a small preview of the palette it applies.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.instance;
    final current = tc.theme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Theme', style: TextStyle(fontSize: 14.5, color: BColor.text)),
          const SizedBox(height: 2),
          Text(
            'Light, dark, follow the phone or your own colours.',
            style: TextStyle(fontSize: 12, color: BColor.dim),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final id in kThemeChoices) ...[
                if (id != kThemeChoices.first) const SizedBox(width: 8),
                Expanded(
                  child: _ThemeCard(
                    key: ValueKey('theme-$id'),
                    id: id,
                    selected: current == id,
                    onTap: () async {
                      await tc.setTheme(prefs, id);
                      onChanged();
                    },
                  ),
                ),
              ],
            ],
          ),
          if (current == 'custom') ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('theme-customize'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              icon: Icon(Icons.tune_rounded, size: 17, color: BColor.accent),
              label: const Text('Customise theme'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _CustomThemeDialog(prefs: prefs, onApplied: onChanged),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({super.key, required this.id, required this.selected, required this.onTap});

  final String id;
  final bool selected;
  final VoidCallback onTap;

  String get _label {
    switch (id) {
      case 'light':
        return 'Light';
      case 'dark':
        return 'Dark';
      case 'custom':
        return 'Custom';
      default:
        return 'System';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = themePreviewFor(id);
    final label = tr(context, _label);
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 52,
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: selected ? BColor.accent : BColor.borderHi, width: selected ? 2 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 13,
                    color: p.panel,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 5),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(color: BColor.accent, shape: BoxShape.circle),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 4,
                            width: 32,
                            decoration: BoxDecoration(color: p.text, borderRadius: BorderRadius.circular(2)),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 4,
                            width: 20,
                            decoration: BoxDecoration(color: p.dim, borderRadius: BorderRadius.circular(2)),
                          ),
                          const Spacer(),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              width: 22,
                              height: 7,
                              decoration: BoxDecoration(color: BColor.accent, borderRadius: BorderRadius.circular(4)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(Icons.check_circle_rounded, size: 13, color: BColor.accent),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? BColor.text : BColor.dim,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom theme editor: background, panel and text colours with a live
/// preview of the chat surface.
class _CustomThemeDialog extends StatefulWidget {
  const _CustomThemeDialog({required this.prefs, required this.onApplied});

  final SharedPreferences prefs;
  final VoidCallback onApplied;

  @override
  State<_CustomThemeDialog> createState() => _CustomThemeDialogState();
}

class _CustomThemeDialogState extends State<_CustomThemeDialog> {
  late Color _bg;
  late Color _panel;
  late Color _text;
  bool _textTouched = false;

  @override
  void initState() {
    super.initState();
    final tc = ThemeController.instance;
    _bg = tc.customBg;
    _panel = tc.customPanel;
    _text = tc.textColor;
  }

  bool get _light => _bg.computeLuminance() > 0.45;

  /// Text colour the custom theme will end up with: the picked one, the fixed
  /// preset from the settings, or the theme default when it is set to Default.
  Color get _pendingText {
    if (_textTouched) return _text;
    final tc = ThemeController.instance;
    if (tc.textColorId == 'default') return _light ? const Color(0xFF172026) : const Color(0xFFE7EBEE);
    return _text;
  }

  Color get _bubble => Color.lerp(_panel, _pendingText, 0.04)!;
  Color get _border => Color.lerp(_bg, _pendingText, 0.12)!;
  Color get _dim => Color.lerp(_pendingText, _bg, 0.36)!;

  Future<void> _apply() async {
    await ThemeController.instance.setCustomTheme(
      widget.prefs,
      bg: _bg,
      panel: _panel,
      customText: _textTouched ? _text : null,
    );
    widget.onApplied();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _editColor(String prefix, String title, Color initial, ValueChanged<Color> onPicked) {
    return showDialog<void>(
      context: context,
      builder: (_) => _ColorPaletteDialog(
        keyPrefix: prefix,
        title: title,
        initial: initial,
        onApply: (c) async => onPicked(c),
        previewBuilder: (ctx, c) {
          if (prefix == 'theme-text') {
            return _TextColorSample(
              color: c,
              dim: Color.lerp(c, _bg, 0.36)!,
              bg: _bg,
              border: _border,
            );
          }
          final bg = prefix == 'theme-bg' ? c : _bg;
          final panel = prefix == 'theme-panel' ? c : _panel;
          final textC = _pendingText;
          return _ChatThemeSample(
            bg: bg,
            panel: panel,
            bubble: Color.lerp(panel, textC, 0.04)!,
            border: Color.lerp(bg, textC, 0.12)!,
            text: textC,
            dim: Color.lerp(textC, bg, 0.36)!,
            accent: BColor.accent,
            height: 96,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = _pendingText;
    return AlertDialog(
      backgroundColor: BColor.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      actionsPadding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      title: Row(
        children: [
          Icon(Icons.palette_outlined, size: 20, color: BColor.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Custom theme', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
          ),
        ],
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  color: BColor.panelHi,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BColor.borderHi),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Preview', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BColor.muted)),
                    const SizedBox(height: 8),
                    _ChatThemeSample(
                      key: const ValueKey('theme-preview'),
                      bg: _bg,
                      panel: _panel,
                      bubble: _bubble,
                      border: _border,
                      text: text,
                      dim: _dim,
                      accent: BColor.accent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ThemeColorRow(
                key: const ValueKey('theme-bg'),
                label: 'Background',
                color: _bg,
                onTap: () => _editColor('theme-bg', 'Background', _bg, (c) => setState(() => _bg = c)),
              ),
              _ThemeColorRow(
                key: const ValueKey('theme-panel'),
                label: 'Panel',
                color: _panel,
                onTap: () => _editColor('theme-panel', 'Panel', _panel, (c) => setState(() => _panel = c)),
              ),
              _ThemeColorRow(
                key: const ValueKey('theme-text'),
                label: 'Text colour',
                color: text,
                onTap: () => _editColor('theme-text', 'Text colour', text, (c) => setState(() {
                  _text = c;
                  _textTouched = true;
                })),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('theme-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('theme-apply'),
          style: FilledButton.styleFrom(
            backgroundColor: BColor.accent,
            foregroundColor: Colors.white,
            minimumSize: const Size(92, 42),
          ),
          onPressed: _apply,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

/// One colour slot inside the custom theme dialog.
class _ThemeColorRow extends StatelessWidget {
  const _ThemeColorRow({super.key, required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: BColor.panelHi,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BColor.border),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: BColor.borderHi),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(label, style: TextStyle(fontSize: 13.5, color: BColor.text)),
              ),
              Text(
                hex,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BColor.dim, fontFamily: 'monospace'),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 18, color: BColor.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mini chat mock shown in theme previews.
class _ChatThemeSample extends StatelessWidget {
  const _ChatThemeSample({
    super.key,
    required this.bg,
    required this.panel,
    required this.bubble,
    required this.border,
    required this.text,
    required this.dim,
    required this.accent,
    this.height = 118,
  });

  final Color bg;
  final Color panel;
  final Color bubble;
  final Color border;
  final Color text;
  final Color dim;
  final Color accent;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 28,
            color: panel,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text('PocketHarness', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: text)),
                const Spacer(),
                Container(
                  width: 26,
                  height: 5,
                  decoration: BoxDecoration(color: dim.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(3)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: bubble,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: border),
                    ),
                    child: Text(
                      'Agent reply in your colours',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: text),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 22,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          decoration: BoxDecoration(
                            color: panel,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: border),
                          ),
                          child: Text(
                            'Message…',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 10.5, color: dim),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 30,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(11)),
                        child: const Icon(Icons.arrow_upward_rounded, size: 13, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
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
    final tc = ThemeController.instance;
    final current = tc.accent;
    final customSelected = current == kCustomAccentId;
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
              Tooltip(
                message: tr(context, 'Custom colour'),
                child: Semantics(
                  label: tr(context, 'Custom colour'),
                  selected: customSelected,
                  button: true,
                  child: InkWell(
                    key: const ValueKey('accent-custom'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => _ColorPaletteDialog(
                        initial: tc.customColor,
                        onApply: (c) async {
                          await ThemeController.instance.setCustomAccent(prefs, c);
                          onChanged();
                        },
                      ),
                    ),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: customSelected ? tc.customColor : BColor.panelHi,
                        border: Border.all(
                          color: customSelected ? Colors.white : BColor.borderHi,
                          width: customSelected ? 2.5 : 1,
                        ),
                      ),
                      child: customSelected
                          ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                          : Container(
                              margin: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(
                                  colors: [
                                    Color(0xFFFF3B30),
                                    Color(0xFFFFCC00),
                                    Color(0xFF34C759),
                                    Color(0xFF00C7BE),
                                    Color(0xFF007AFF),
                                    Color(0xFFAF52DE),
                                    Color(0xFFFF3B30),
                                  ],
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(color: BColor.panelHi, shape: BoxShape.circle),
                                  child: Icon(Icons.palette_outlined, size: 12, color: BColor.dim),
                                ),
                              ),
                            ),
                    ),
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

/// Text colour swatches (Settings → Appearance).
class _TextColorPicker extends StatelessWidget {
  const _TextColorPicker({required this.prefs, required this.onChanged});

  final SharedPreferences prefs;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.instance;
    final current = tc.textColorId;
    final customSelected = current == kCustomTextId;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Text colour', style: TextStyle(fontSize: 14.5, color: BColor.text)),
          const SizedBox(height: 2),
          Text(
            'Messages, headings and labels. Secondary text follows automatically.',
            style: TextStyle(fontSize: 12, color: BColor.dim),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              for (final t in kTextChoices)
                Semantics(
                  label: t.label,
                  selected: t.id == current,
                  button: true,
                  child: Tooltip(
                    message: t.label,
                    child: InkWell(
                      key: ValueKey('text-${t.id}'),
                      borderRadius: BorderRadius.circular(20),
                      onTap: () async {
                        await tc.setTextColor(prefs, t.id);
                        onChanged();
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.color == 0 ? tc.defaultTextColor : Color(t.color),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: t.id == current ? BColor.accent : BColor.borderHi,
                            width: t.id == current ? 2.5 : 1,
                          ),
                        ),
                        child: t.id == current
                            ? Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: (t.color == 0 ? tc.defaultTextColor : Color(t.color)).computeLuminance() > 0.5
                                    ? const Color(0xDD000000)
                                    : Colors.white,
                              )
                            : Text(
                                'A',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: (t.color == 0 ? tc.defaultTextColor : Color(t.color)).computeLuminance() > 0.5
                                      ? const Color(0xDD000000)
                                      : Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              Tooltip(
                message: tr(context, 'Custom colour'),
                child: Semantics(
                  label: tr(context, 'Custom colour'),
                  selected: customSelected,
                  button: true,
                  child: InkWell(
                    key: const ValueKey('text-custom'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => _ColorPaletteDialog(
                        keyPrefix: 'text-custom',
                        title: 'Text colour',
                        initial: tc.customTextColor,
                        onApply: (c) async {
                          await tc.setCustomText(prefs, c);
                          onChanged();
                        },
                        previewBuilder: (ctx, c) => _TextColorSample(
                          color: c,
                          dim: Color.lerp(c, BColor.bg, 0.36)!,
                          bg: BColor.bg,
                          border: BColor.border,
                        ),
                      ),
                    ),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: customSelected ? tc.customTextColor : BColor.panelHi,
                        border: Border.all(
                          color: customSelected ? BColor.accent : BColor.borderHi,
                          width: customSelected ? 2.5 : 1,
                        ),
                      ),
                      child: customSelected
                          ? Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: tc.customTextColor.computeLuminance() > 0.5 ? const Color(0xDD000000) : Colors.white,
                            )
                          : Container(
                              margin: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(
                                  colors: [
                                    Color(0xFFFF3B30),
                                    Color(0xFFFFCC00),
                                    Color(0xFF34C759),
                                    Color(0xFF00C7BE),
                                    Color(0xFF007AFF),
                                    Color(0xFFAF52DE),
                                    Color(0xFFFF3B30),
                                  ],
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(color: BColor.panelHi, shape: BoxShape.circle),
                                  child: Icon(Icons.format_color_text_rounded, size: 12, color: BColor.dim),
                                ),
                              ),
                            ),
                    ),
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

/// Sample text rendered in the candidate colour for the text colour palette.
class _TextColorSample extends StatelessWidget {
  const _TextColorSample({required this.color, required this.dim, required this.bg, required this.border});

  final Color color;
  final Color dim;
  final Color bg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'The agent reply looks like this.',
            style: TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w500, color: color),
          ),
          const SizedBox(height: 5),
          Text(
            'Secondary text follows the main colour.',
            style: TextStyle(fontSize: 11.5, height: 1.35, color: dim),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color, width: 1.2),
                ),
                child: Text(
                  hex,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color, fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sample used when no custom preview is supplied: the accent on a button,
/// a link-like line and the hex value.
class _AccentPreview extends StatelessWidget {
  const _AccentPreview({required this.color, required this.hex});

  final Color color;
  final String hex;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(17)),
                child: Text(
                  'Send',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Buttons, links, selection and indicators.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: color),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color, width: 1.2),
              ),
              child: Text(
                hex,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Pop-up palette for any custom colour slot: a saturation/brightness field,
/// a hue bar, a live preview and Apply / Cancel.
class _ColorPaletteDialog extends StatefulWidget {
  const _ColorPaletteDialog({
    required this.initial,
    required this.onApply,
    this.title = 'Pick a colour',
    this.keyPrefix = 'accent-custom',
    this.previewBuilder,
  });

  final Color initial;
  final Future<void> Function(Color color) onApply;
  final String title;
  final String keyPrefix;
  final Widget Function(BuildContext context, Color color)? previewBuilder;

  @override
  State<_ColorPaletteDialog> createState() => _ColorPaletteDialogState();
}

class _ColorPaletteDialogState extends State<_ColorPaletteDialog> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initial);
  }

  Color get _color => _hsv.toColor();

  String get _hex {
    final rgb = _color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _setSv(Offset local, Size size) {
    const pad = _SvFieldPainter.pad;
    final s = ((local.dx - pad) / (size.width - pad * 2)).clamp(0.0, 1.0);
    final v = (1 - (local.dy - pad) / (size.height - pad * 2)).clamp(0.0, 1.0);
    setState(() => _hsv = _hsv.withSaturation(s).withValue(v));
  }

  void _setHue(Offset local, double width) {
    final h = (local.dx / width).clamp(0.0, 1.0) * 360.0;
    setState(() => _hsv = _hsv.withHue(h >= 360 ? 0 : h));
  }

  Future<void> _apply() async {
    await widget.onApply(_color);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _color;
    return AlertDialog(
      backgroundColor: BColor.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      actionsPadding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      title: Row(
        children: [
          Icon(Icons.palette_outlined, size: 20, color: selected),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
          ),
        ],
      ),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  color: BColor.panelHi,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BColor.borderHi),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Preview', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BColor.muted)),
                    const SizedBox(height: 8),
                    widget.previewBuilder?.call(context, selected) ?? _AccentPreview(color: selected, hex: _hex),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (ctx, box) {
                  final size = Size(box.maxWidth, 150);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GestureDetector(
                      key: ValueKey('${widget.keyPrefix}-sv'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _setSv(d.localPosition, size),
                      onPanDown: (d) => _setSv(d.localPosition, size),
                      onPanUpdate: (d) => _setSv(d.localPosition, size),
                      child: CustomPaint(
                        size: size,
                        painter: _SvFieldPainter(
                          hue: _hsv.hue,
                          saturation: _hsv.saturation,
                          value: _hsv.value,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (ctx, box) {
                  final width = box.maxWidth;
                  return SizedBox(
                    height: 28,
                    child: GestureDetector(
                      key: ValueKey('${widget.keyPrefix}-hue'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _setHue(d.localPosition, width),
                      onPanDown: (d) => _setHue(d.localPosition, width),
                      onPanUpdate: (d) => _setHue(d.localPosition, width),
                      child: CustomPaint(
                        size: Size(width, 28),
                        painter: _HueBarPainter(hue: _hsv.hue, thumb: selected),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: ValueKey('${widget.keyPrefix}-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: ValueKey('${widget.keyPrefix}-apply'),
          style: FilledButton.styleFrom(
            backgroundColor: selected,
            foregroundColor: Colors.white,
            minimumSize: const Size(92, 42),
          ),
          onPressed: _apply,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

/// Saturation (x) / brightness (y) field of the custom accent palette.
class _SvFieldPainter extends CustomPainter {
  _SvFieldPainter({required this.hue, required this.saturation, required this.value});

  final double hue;
  final double saturation;
  final double value;

  /// Inset of the gradient field so the thumb stays fully visible at the edges.
  static const double pad = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(pad, pad, size.width - pad * 2, size.height - pad * 2);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));
    final h = hue >= 360 ? 0.0 : hue;
    canvas.drawRect(rect, Paint()..color = HSVColor.fromAHSV(1, h, 1, 1).toColor());
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Colors.black],
        ).createShader(rect),
    );
    canvas.restore();
    final thumb = Offset(rect.left + saturation * rect.width, rect.top + (1 - value) * rect.height);
    canvas.drawCircle(thumb, 9, Paint()..color = HSVColor.fromAHSV(1, h, saturation, value).toColor());
    canvas.drawCircle(
      thumb,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawCircle(
      thumb,
      10.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(covariant _SvFieldPainter old) =>
      old.hue != hue || old.saturation != saturation || old.value != value;
}

/// Rainbow hue bar with a thumb in the currently selected colour.
class _HueBarPainter extends CustomPainter {
  _HueBarPainter({required this.hue, required this.thumb});

  final double hue;
  final Color thumb;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Rect.fromLTWH(0, size.height / 2 - 7, size.width, 14);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, const Radius.circular(7)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (final h in const [0.0, 60.0, 120.0, 180.0, 240.0, 300.0, 360.0])
              HSVColor.fromAHSV(1, h >= 360 ? 0 : h, 1, 1).toColor(),
          ],
        ).createShader(bar),
    );
    final x = (hue / 360.0).clamp(0.0, 1.0) * size.width;
    final center = Offset(x.clamp(9.0, size.width - 9.0), size.height / 2);
    canvas.drawCircle(center, 9, Paint()..color = thumb);
    canvas.drawCircle(
      center,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawCircle(
      center,
      10.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(covariant _HueBarPainter old) => old.hue != hue || old.thumb != thumb;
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
