import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_platform.dart';
import '../gateway_controller.dart';
import '../harness_catalog.dart';
import 'desktop_kit.dart';
import 'desktop_nav.dart';

/// Harness cards: what is installed on this PC, a debug-mode launcher for each
/// harness and the button that makes the gateway serve it to the phone.
class HarnessesPage extends StatefulWidget {
  const HarnessesPage({super.key, required this.controller, required this.onNavigate});

  final GatewayController controller;
  final ValueChanged<DesktopSection> onNavigate;

  @override
  State<HarnessesPage> createState() => _HarnessesPageState();
}

class _HarnessesPageState extends State<HarnessesPage> {
  CdpStatus? _cdp;
  bool _bionicRunning = false;
  final Map<String, HarnessAvailability> _avail = {};
  bool _probing = false;
  bool _bionicBusy = false;
  BionicLaunchResult? _bionicResult;
  final Set<String> _launching = {};
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _refreshCdp();
    _probeAll();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _refreshCdp());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refreshCdp() async {
    final cdp = await DesktopPlatform.probeCdp(widget.controller.cdpPort);
    final running = await DesktopPlatform.isBionicRunning();
    if (!mounted) return;
    setState(() {
      _cdp = cdp;
      _bionicRunning = running;
    });
  }

  Future<void> _probeAll() async {
    if (_probing) return;
    setState(() => _probing = true);
    final next = <String, HarnessAvailability>{};
    for (final h in kDesktopHarnesses) {
      next[h.id] = await DesktopPlatform.probeHarness(h);
    }
    if (!mounted) return;
    setState(() {
      _avail
        ..clear()
        ..addAll(next);
      _probing = false;
    });
  }

  String _bionicText(BuildContext context, BionicLaunchResult r) {
    final port = widget.controller.cdpPort;
    switch (r.state) {
      case 'ready':
        return tr(context, 'CDP is ready on port $port.');
      case 'port_busy':
        return tr(context, 'Port $port is busy: ${r.holderName.isEmpty ? 'unknown program' : r.holderName} (PID ${r.holderPid}) is not a CDP endpoint. Close that program or pick another CDP port in Settings.');
      case 'exe_not_found':
        return tr(context, 'Bionic.exe was not found. Install LM Studio Bionic or set BIONIC_EXE_DEFAULT.');
      case 'timeout':
        return tr(context, 'Bionic started, but CDP did not answer in time. Check the port in Settings or restart Bionic.');
      case 'script_missing':
        return tr(context, 'scripts/bionic-debug.ps1 was not found in the PocketHarness folder.');
      default:
        return r.message.isEmpty ? tr(context, 'Could not start Bionic with CDP') : r.message;
    }
  }

  Future<bool> _confirmRestart(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'Restart Bionic to enable CDP?'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Text(
            tr(ctx, 'Bionic is running without the CDP port. Restarting closes it and starts it again with the port; active agent replies will be interrupted.'),
            style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, 'Cancel'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr(ctx, 'Restart Bionic'))),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _launchBionic({bool restart = false}) async {
    if (_bionicBusy) return;
    final ctrl = widget.controller;
    if (ctrl.repoDir.isEmpty) {
      showDSnack(context, tr(context, 'PocketHarness folder not found. Choose it in Settings.'), error: true);
      return;
    }
    if (!restart && _cdp?.online != true && _bionicRunning) {
      if (!await _confirmRestart(context) || !mounted) return;
      restart = true;
    }
    setState(() {
      _bionicBusy = true;
      _bionicResult = null;
    });
    final r = await DesktopPlatform.launchBionicDebug(repoDir: ctrl.repoDir, port: ctrl.cdpPort, restart: restart);
    if (!mounted) return;
    if (r.state == 'needs_restart' && !restart) {
      setState(() => _bionicBusy = false);
      if (await _confirmRestart(context) && mounted) await _launchBionic(restart: true);
      return;
    }
    setState(() {
      _bionicBusy = false;
      _bionicResult = r;
    });
    await _refreshCdp();
    if (mounted && r.ok) showDSnack(context, tr(context, 'Bionic is running with CDP'));
  }

  Future<void> _launchCli(DesktopHarness h) async {
    if (_launching.contains(h.id)) return;
    final a = _avail[h.id];
    if (a == null || !a.available) {
      showDSnack(context, tr(context, '${h.bin.isEmpty ? h.name : h.bin} was not found on this PC'), error: true);
      return;
    }
    setState(() => _launching.add(h.id));
    final r = await DesktopPlatform.launchCliDebug(h, workDir: widget.controller.repoDir);
    if (!mounted) return;
    setState(() => _launching.remove(h.id));
    if (r.ok) {
      showDSnack(context, tr(context, 'Opened a terminal: ${h.name}'));
    } else if (r.error == 'lms_not_found') {
      showDSnack(context, tr(context, 'lms was not found. Start LM Studio Server from LM Studio or add lms to PATH.'), error: true);
    } else {
      showDSnack(context, tr(context, 'Could not open a terminal: ${r.error}'), error: true);
    }
  }

  Future<void> _useHarness(String id, String name) async {
    final ctrl = widget.controller;
    await ctrl.applySettings(
      newRepoDir: ctrl.repoDir,
      newPort: ctrl.port,
      newHarness: id,
      newExtraArgs: ctrl.extraArgs,
      newCdpPort: ctrl.cdpPort,
    );
    if (mounted) showDSnack(context, tr(context, 'Gateway now uses $name'));
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DPageHeader(
          title: tr(context, 'Harnesses'),
          subtitle: tr(context, 'Agent harnesses on this PC: what is installed, how to open each one in debug mode and what the gateway serves to the phone.'),
        ),
        DStack(
          gap: 14,
          children: [
            DSectionTitle(tr(context, 'Bionic CDP')),
            _BionicCard(
              controller: ctrl,
              cdp: _cdp,
              running: _bionicRunning,
              busy: _bionicBusy,
              result: _bionicResult,
              resultText: _bionicResult == null ? null : _bionicText(context, _bionicResult!),
              onLaunch: () => _launchBionic(),
              onRestart: () => _launchBionic(restart: true),
            ),
            DSectionTitle(
              tr(context, 'Harnesses'),
              trailing: TextButton.icon(
                onPressed: _probing
                    ? null
                    : () {
                        _probeAll();
                        _refreshCdp();
                      },
                icon: _probing
                    ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: Text(tr(context, 'Check again')),
              ),
            ),
            for (final h in kDesktopHarnesses)
              _HarnessCard(
                harness: h,
                availability: _avail[h.id],
                probing: _probing && !_avail.containsKey(h.id),
                current: ctrl.harness == h.id,
                launching: _launching.contains(h.id),
                onDebug: () => _launchCli(h),
                onUse: () => _useHarness(h.id, h.name),
              ),
            _AutoCard(current: ctrl.harness == 'auto', onUse: () => _useHarness('auto', tr(context, 'Auto-detect'))),
          ],
        ),
      ],
    );
  }
}

class _BionicCard extends StatelessWidget {
  const _BionicCard({
    required this.controller,
    required this.cdp,
    required this.running,
    required this.busy,
    required this.result,
    required this.resultText,
    required this.onLaunch,
    required this.onRestart,
  });

  final GatewayController controller;
  final CdpStatus? cdp;
  final bool running;
  final bool busy;
  final BionicLaunchResult? result;
  final String? resultText;
  final VoidCallback onLaunch;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final online = cdp?.online == true;
    final port = controller.cdpPort;
    return DCard(
      title: 'LM Studio Bionic',
      subtitle: '${tr(context, 'CDP port')}: $port',
      leadingIcon: Icons.memory_rounded,
      borderColor: online ? null : (running ? BColor.amber.withValues(alpha: 0.45) : null),
      trailing: DStatusPill(
        label: online
            ? tr(context, 'CDP online')
            : (running ? tr(context, 'Running without CDP') : tr(context, 'CDP offline')),
        color: online ? BColor.green : (running ? BColor.amber : BColor.muted),
        icon: online
            ? Icons.check_circle_rounded
            : (running ? Icons.warning_amber_rounded : Icons.power_off_rounded),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (online)
            DKeyValue(label: tr(context, 'Browser'), value: cdp!.browser, mono: true)
          else if (running)
            DNotice(
              icon: Icons.warning_amber_rounded,
              color: BColor.amber,
              text: tr(context, 'Bionic is running without the CDP port, so the phone cannot control it. Restart Bionic to enable CDP. Active agent replies will be interrupted.'),
            )
          else
            Text(
              tr(context, 'Bionic is not running with the CDP port. Start it here to let the phone send tasks and switch models.'),
              style: TextStyle(fontSize: 13, height: 1.4, color: BColor.dim),
            ),
          const SizedBox(height: 12),
          if (busy)
            DNotice(icon: Icons.hourglass_top_rounded, color: BColor.accent, text: tr(context, 'Starting Bionic and waiting for CDP…'), busy: true)
          else if (resultText != null && result != null)
            DNotice(
              icon: result!.ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
              color: result!.ok ? BColor.green : BColor.red,
              text: resultText!,
            ),
          if (busy || resultText != null) const SizedBox(height: 12),
          Row(
            children: [
              if (!online)
                FilledButton.icon(
                  onPressed: busy ? null : onLaunch,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(running ? tr(context, 'Restart Bionic with CDP') : tr(context, 'Start Bionic with CDP')),
                )
              else
                OutlinedButton.icon(
                  onPressed: busy ? null : onRestart,
                  icon: const Icon(Icons.restart_alt_rounded, size: 17),
                  label: Text(tr(context, 'Restart Bionic with CDP')),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr(context, 'The launcher checks the port, stops a stale adb server if it holds the port and waits until CDP actually answers.'),
                  style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HarnessCard extends StatelessWidget {
  const _HarnessCard({
    required this.harness,
    required this.availability,
    required this.probing,
    required this.current,
    required this.launching,
    required this.onDebug,
    required this.onUse,
  });

  final DesktopHarness harness;
  final HarnessAvailability? availability;
  final bool probing;
  final bool current;
  final bool launching;
  final VoidCallback onDebug;
  final VoidCallback onUse;

  IconData get _icon {
    switch (harness.kind) {
      case HarnessKind.bionic:
        return Icons.memory_rounded;
      case HarnessKind.openai:
        return Icons.api_rounded;
      case HarnessKind.genericCli:
        return Icons.code_rounded;
      case HarnessKind.cli:
        return Icons.terminal_rounded;
    }
  }

  Widget? _pill(BuildContext context) {
    final a = availability;
    if (harness.kind == HarnessKind.genericCli) return null;
    if (a == null) {
      return probing ? DStatusPill(label: tr(context, 'Checking…'), color: BColor.muted) : null;
    }
    if (harness.kind == HarnessKind.openai) {
      return DStatusPill(
        label: a.available ? tr(context, 'Server answers') : tr(context, 'Server is not running'),
        color: a.available ? BColor.green : BColor.muted,
      );
    }
    return DStatusPill(
      label: a.available ? tr(context, 'Installed') : tr(context, 'Not found'),
      color: a.available ? BColor.green : BColor.muted,
      icon: a.available ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = availability;
    final canDebug = harness.canLaunchDebug && a != null && a.available && !launching;
    final pill = _pill(context);
    return DCard(
      title: harness.name,
      subtitle: harness.id,
      leadingIcon: _icon,
      trailing: pill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, harness.description), style: TextStyle(fontSize: 13, height: 1.45, color: BColor.text)),
          if (harness.debugCommand.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: BColor.codeBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: BColor.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.terminal_rounded, size: 14, color: BColor.muted),
                  const SizedBox(width: 8),
                  Expanded(child: SelectableText(harness.debugCommand, style: monoStyle(size: 12.5))),
                ],
              ),
            ),
          ],
          if (harness.debugHint.isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(tr(context, harness.debugHint), style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim)),
          ],
          const SizedBox(height: 5),
          Text(tr(context, harness.install), style: TextStyle(fontSize: 12, height: 1.4, color: BColor.muted)),
          if (a != null && a.available && a.path != null) ...[
            const SizedBox(height: 4),
            Text(a.path!, style: monoStyle(size: 11.5, color: BColor.muted)),
          ],
          const SizedBox(height: 8),
          Text(harness.capabilities.join(' · '), style: monoStyle(size: 11.5, color: BColor.muted)),
          const SizedBox(height: 14),
          Row(
            children: [
              if (harness.canLaunchDebug) ...[
                FilledButton.icon(
                  onPressed: canDebug ? onDebug : null,
                  icon: launching
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.terminal_rounded, size: 16),
                  label: Text(harness.kind == HarnessKind.openai ? tr(context, 'Start LM Studio server') : tr(context, 'Debug launch')),
                ),
                const SizedBox(width: 8),
              ],
              OutlinedButton.icon(
                onPressed: current ? null : onUse,
                icon: Icon(current ? Icons.check_rounded : Icons.dns_outlined, size: 16),
                label: Text(current ? tr(context, 'Gateway uses it') : tr(context, 'Use with gateway')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AutoCard extends StatelessWidget {
  const _AutoCard({required this.current, required this.onUse});

  final bool current;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    return DCard(
      title: tr(context, 'Auto-detect'),
      subtitle: 'auto',
      leadingIcon: Icons.manage_search_rounded,
      trailing: current ? DStatusPill(label: tr(context, 'Gateway uses it'), color: BColor.accent, icon: Icons.check_rounded) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr(context, kAutoHarnessDescription), style: TextStyle(fontSize: 13, height: 1.45, color: BColor.text)),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: current ? null : onUse,
                icon: Icon(current ? Icons.check_rounded : Icons.manage_search_rounded, size: 16),
                label: Text(current ? tr(context, 'Gateway uses it') : tr(context, 'Use auto-detect')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
