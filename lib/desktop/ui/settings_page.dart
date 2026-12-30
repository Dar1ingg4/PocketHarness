import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_platform.dart';
import '../desktop_updater.dart';
import '../gateway_controller.dart';
import '../harness_catalog.dart';
import 'appearance_settings.dart';
import 'desktop_kit.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller, required this.prefs});

  final GatewayController controller;
  final SharedPreferences prefs;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _port;
  late final TextEditingController _cdp;
  late final TextEditingController _args;
  late String _harness;
  bool _autostart = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    _port = TextEditingController(text: '${c.port}');
    _cdp = TextEditingController(text: '${c.cdpPort}');
    _args = TextEditingController(text: c.extraArgs);
    _harness = c.harness;
    DesktopPlatform.isAutostartEnabled().then((v) {
      if (mounted) setState(() => _autostart = v);
    });
  }

  @override
  void dispose() {
    _port.dispose();
    _cdp.dispose();
    _args.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final p = int.tryParse(_port.text.trim());
    final cdp = int.tryParse(_cdp.text.trim());
    if (p == null || p < 1 || p > 65535) {
      setState(() => _error = tr(context, 'Port must be a number between 1 and 65535'));
      return;
    }
    if (cdp == null || cdp < 1 || cdp > 65535) {
      setState(() => _error = tr(context, 'Port must be a number between 1 and 65535'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final c = widget.controller;
    final wasRunning = c.running;
    await c.applySettings(
      newRepoDir: c.repoDir,
      newPort: p,
      newHarness: _harness,
      newExtraArgs: _args.text.trim(),
      newCdpPort: cdp,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    showDSnack(context, wasRunning ? tr(context, 'Settings saved, gateway restarted') : tr(context, 'Settings saved'));
  }

  Future<void> _applyRepo(String dir) async {
    final c = widget.controller;
    await c.applySettings(
      newRepoDir: dir,
      newPort: c.port,
      newHarness: c.harness,
      newExtraArgs: c.extraArgs,
      newCdpPort: c.cdpPort,
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickFolder() async {
    try {
      final uri = await FilePicker.pickDirectory(dialogTitle: tr(context, 'Choose the PocketHarness folder'));
      if (uri == null || !mounted) return;
      final dir = uri.isScheme('file') ? uri.toFilePath() : uri.path;
      final found = findRepoDir(configured: dir);
      if (found == null) {
        showDSnack(context, tr(context, 'That folder has no bridge/bridge.mjs. Choose the PocketHarness folder.'), error: true);
        return;
      }
      await _applyRepo(found);
      if (mounted) showDSnack(context, tr(context, 'PocketHarness folder saved'));
    } catch (e) {
      if (mounted) showDSnack(context, '$e', error: true);
    }
  }

  Future<void> _detect() async {
    final found = findRepoDir();
    if (found == null) {
      showDSnack(context, tr(context, 'PocketHarness folder not found. Choose it manually.'), error: true);
      return;
    }
    await _applyRepo(found);
    if (mounted) showDSnack(context, tr(context, 'PocketHarness folder saved'));
  }

  Future<void> _toggleAutostart(bool v) async {
    final r = await DesktopPlatform.setAutostart(v);
    if (!mounted) return;
    if (r.ok) {
      setState(() => _autostart = v);
      showDSnack(context, v ? tr(context, 'Autostart is on') : tr(context, 'Autostart is off'));
    } else {
      showDSnack(context, tr(context, 'Could not change autostart: ${r.error}'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final repo = c.repoDir;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DPageHeader(
          title: tr(context, 'Settings'),
          subtitle: tr(context, 'Gateway launch, Windows startup and the same appearance options as the phone app.'),
        ),
        DStack(
          gap: 14,
          children: [
            DSectionTitle(tr(context, 'Gateway')),
            DCard(
              title: tr(context, 'PocketHarness folder'),
              subtitle: repo.isEmpty
                  ? tr(context, 'Not found yet. Choose the folder that contains bridge/bridge.mjs.')
                  : tr(context, 'The app starts bridge/bridge.mjs from this folder and launches Bionic with scripts/bionic-debug.ps1.'),
              leadingIcon: Icons.folder_outlined,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickFolder,
                    icon: const Icon(Icons.folder_open_rounded, size: 16),
                    label: Text(tr(context, 'Choose folder…')),
                  ),
                  const SizedBox(width: 6),
                  TextButton.icon(
                    onPressed: _detect,
                    icon: const Icon(Icons.search_rounded, size: 16),
                    label: Text(tr(context, 'Find automatically')),
                  ),
                ],
              ),
              child: repo.isEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      decoration: BoxDecoration(
                        color: BColor.codeBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BColor.border),
                      ),
                      child: Text(tr(context, 'Not found'), style: TextStyle(fontSize: 13.5, color: BColor.muted)),
                    )
                  : DAddressBox(value: repo, copyLabel: tr(context, 'Copy')),
            ),
            DCard(
              title: tr(context, 'Launch options'),
              leadingIcon: Icons.tune_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _port,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: monoStyle(size: 13),
                          decoration: InputDecoration(labelText: tr(context, 'Gateway port')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _cdp,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: monoStyle(size: 13),
                          decoration: InputDecoration(labelText: tr(context, 'Bionic CDP port')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _harness,
                    isExpanded: true,
                    dropdownColor: BColor.panel,
                    style: TextStyle(fontSize: 13.5, color: BColor.text),
                    decoration: InputDecoration(labelText: tr(context, 'Harness for the gateway')),
                    items: [
                      DropdownMenuItem(value: 'auto', child: Text(tr(context, 'Auto-detect'))),
                      for (final h in kDesktopHarnesses) DropdownMenuItem(value: h.id, child: Text('${h.name} (${h.id})')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _harness = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _args,
                    style: monoStyle(size: 12.5),
                    decoration: InputDecoration(
                      labelText: tr(context, 'Extra arguments for node bridge.mjs'),
                      hintText: r'--claude-cwd "D:\work" --claude-model sonnet',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(context, 'Arguments are passed to node bridge.mjs as written. Changing a port, the harness or the arguments restarts a running gateway.'),
                    style: TextStyle(fontSize: 12, height: 1.4, color: BColor.dim),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_error!, style: TextStyle(fontSize: 12.5, color: BColor.red)),
                    ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.check_rounded, size: 17),
                        label: Text(tr(context, 'Save and apply')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          c.running
                              ? tr(context, 'The gateway is running: changed launch options restart it.')
                              : tr(context, 'The gateway is stopped: the options apply on the next start.'),
                          style: TextStyle(fontSize: 12.5, color: BColor.dim),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            DSectionTitle(tr(context, 'Windows')),
            DCard(
              child: DSwitchRow(
                label: tr(context, 'Start PocketHarness Desktop with Windows'),
                subtitle: tr(context, 'Uses the HKCU Run entry named PocketHarness (it replaces the old tray autostart).'),
                value: _autostart,
                onChanged: _toggleAutostart,
              ),
            ),
            DSectionTitle(tr(context, 'Language')),
            DCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr(context, 'Interface language'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: BColor.text)),
                        const SizedBox(height: 2),
                        Text(tr(context, 'The same 15 languages as the phone app.'), style: TextStyle(fontSize: 12, color: BColor.dim)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: L10n.nativeNames.containsKey(L10n.preference) ? L10n.preference : 'system',
                    dropdownColor: BColor.panel,
                    style: TextStyle(fontSize: 13.5, color: BColor.text),
                    items: [
                      for (final e in L10n.nativeNames.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.key == 'system' ? tr(context, 'System') : e.value)),
                    ],
                    onChanged: (v) {
                      if (v != null) L10n.setPreference(widget.prefs, v);
                    },
                  ),
                ],
              ),
            ),
            DSectionTitle(tr(context, 'Appearance')),
            DCard(child: AppearanceSettings(prefs: widget.prefs)),
            DSectionTitle(tr(context, 'Updates')),
            const _DesktopUpdatesCard(),
          ],
        ),
      ],
    );
  }
}

/// Settings → Updates: current desktop version, a manual check and the
/// in-app download + silent install (Inno Setup on Windows).
class _DesktopUpdatesCard extends StatelessWidget {
  const _DesktopUpdatesCard();

  @override
  Widget build(BuildContext context) {
    final u = DesktopUpdater.instance;
    return ListenableBuilder(
      listenable: u,
      builder: (context, _) {
        final r = u.release;
        final phase = u.phase;
        String status;
        Color color = BColor.dim;
        switch (phase) {
          case DesktopUpdatePhase.checking:
            status = tr(context, 'Checking for updates…');
            break;
          case DesktopUpdatePhase.upToDate:
            status = tr(context, 'You are running the latest version');
            color = BColor.green;
            break;
          case DesktopUpdatePhase.available:
            status = r != null ? '${tr(context, 'Update available')}: ${r.version}' : '';
            color = BColor.accent;
            break;
          case DesktopUpdatePhase.downloading:
            status = '${tr(context, 'Downloading the update')}… ${(u.progress * 100).round()}%';
            color = BColor.accent;
            break;
          case DesktopUpdatePhase.downloaded:
            status = u.downloadedPath != null
                ? '${tr(context, 'Update downloaded')}: ${u.downloadedPath}'
                : tr(context, 'Update downloaded');
            color = BColor.green;
            break;
          case DesktopUpdatePhase.error:
            status = '${tr(context, 'Update check failed')}: ${u.error ?? ''}';
            color = BColor.red;
            break;
          default:
            status = tr(context, 'The desktop app checks GitHub Releases on every launch.');
        }
        final canInstall = phase == DesktopUpdatePhase.available && r != null;
        return DCard(
          title: tr(context, 'PocketHarness Desktop'),
          leadingIcon: Icons.system_update_alt_rounded,
          trailing: u.currentVersion.isNotEmpty
              ? DChip('v${u.currentVersion}', mono: true)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(status, style: TextStyle(fontSize: 13, height: 1.4, color: color)),
              if (phase == DesktopUpdatePhase.downloading) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: u.progress <= 0 ? null : u.progress, minHeight: 6),
                ),
              ],
              if (phase == DesktopUpdatePhase.available && r != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    r.hasAsset
                        ? tr(context, 'The installer downloads in the app and starts the update. The app closes while the files are replaced.')
                        : tr(context, 'This release has no installer for this platform. Download it from the GitHub release page.'),
                    style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: u.busy ? null : () => u.check(),
                    icon: u.busy && phase == DesktopUpdatePhase.checking
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.refresh_rounded, size: 17),
                    label: Text(tr(context, 'Check for updates')),
                  ),
                  if (canInstall) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => u.downloadAndInstall(),
                      icon: const Icon(Icons.download_rounded, size: 17),
                      label: Text(tr(context, 'Download and install')),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
