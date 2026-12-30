import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_platform.dart';
import '../desktop_updater.dart';
import '../gateway_controller.dart';
import 'access_widgets.dart';
import 'desktop_kit.dart';
import 'desktop_nav.dart';
import 'format.dart';
import 'stopped_state.dart';

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key, required this.controller, required this.onNavigate});

  final GatewayController controller;
  final ValueChanged<DesktopSection> onNavigate;

  String _startErrorText(BuildContext context, String code) {
    switch (code) {
      case 'repo_not_found':
        return tr(context, 'PocketHarness folder not found. Choose the folder that contains bridge/bridge.mjs in Settings.');
      case 'node_not_found':
        return tr(context, 'Could not run node. Install Node.js and make sure node is on PATH.');
      case 'port_owner_unknown':
        return tr(context, 'The gateway is running, but its process was not found on this port.');
      default:
        return code;
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = controller.overview;
    final pending = o?.activePending ?? const [];
    final header = DPageHeader(
      title: tr(context, 'Overview'),
      subtitle: tr(context, 'The gateway on this PC, access requests and connected devices.'),
    );

    if (!controller.running) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          DStack(
            children: [
              DStoppedState(
                controller: controller,
                title: tr(context, 'Gateway is stopped'),
                text: tr(context, 'PocketHarness Desktop runs the gateway on this PC: it serves the phone app and shows its state here.'),
              ),
              _DesktopUpdateNotice(onOpenSettings: () => onNavigate(DesktopSection.settings)),
              if (controller.lastError != null && controller.phase == GatewayPhase.stopped)
                DErrorNotice(text: _startErrorText(context, controller.lastError!)),
              if (controller.repoDir.isEmpty)
                DNotice(
                  icon: Icons.folder_off_outlined,
                  color: BColor.amber,
                  text: tr(context, 'PocketHarness folder not found. Choose the folder that contains bridge/bridge.mjs.'),
                  action: TextButton(onPressed: () => onNavigate(DesktopSection.settings), child: Text(tr(context, 'Open settings'))),
                ),
            ],
          ),
        ],
      );
    }

    final health = controller.health;
    final harnessLine = health != null ? '${health.harnessName} (${health.harnessId})' : controller.harness;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        DStack(
          gap: 16,
          children: [
            _DesktopUpdateNotice(onOpenSettings: () => onNavigate(DesktopSection.settings)),
            if (controller.external)
              DNotice(
                icon: Icons.info_outline_rounded,
                color: BColor.accent,
                text: tr(context, 'The gateway was already running before PocketHarness Desktop started. Stop still closes it.'),
              ),
            if (pending.isNotEmpty) ...[
              DSectionTitle(tr(context, 'Access requests')),
              PendingRequestsPanel(controller: controller),
            ],
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    value: '${pending.length}',
                    label: tr(context, 'Access requests'),
                    color: pending.isNotEmpty ? BColor.amber : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: _StatTile(value: '${o?.devices.length ?? 0}', label: tr(context, 'Devices'))),
                const SizedBox(width: 12),
                Expanded(child: _StatTile(value: '${o?.rememberedCount ?? 0}', label: tr(context, 'Remembered'))),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatTile(
                    value: o?.passwordSet == true ? tr(context, 'Set') : tr(context, 'Not set'),
                    label: tr(context, 'Remote-control password'),
                    color: o?.passwordSet == true ? null : BColor.amber,
                  ),
                ),
              ],
            ),
            DCard(
              title: tr(context, 'Gateway'),
              subtitle: controller.external ? tr(context, 'Started outside this app') : tr(context, 'Started by this app'),
              leadingIcon: Icons.dns_outlined,
              trailing: DStatusPill(label: tr(context, 'Running'), color: BColor.green, icon: Icons.check_circle_rounded),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DKeyValue(label: tr(context, 'Version'), value: o?.version ?? health?.version ?? '—'),
                  DKeyValue(label: tr(context, 'Host'), value: o?.hostname ?? '—'),
                  DKeyValue(label: tr(context, 'Harness'), value: harnessLine),
                  DKeyValue(label: tr(context, 'Port'), value: '${controller.port}', mono: true),
                  if (controller.pid != null) DKeyValue(label: 'PID', value: '${controller.pid}', mono: true),
                  if (controller.startedAt != null)
                    DKeyValue(label: tr(context, 'Started at'), value: formatClock(controller.startedAt!.millisecondsSinceEpoch), mono: true),
                  DKeyValue(label: tr(context, 'Address'), value: controller.baseUrl, mono: true),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => DesktopPlatform.openExternal('${controller.baseUrl}/admin'),
                        icon: const Icon(Icons.open_in_new_rounded, size: 16),
                        label: Text(tr(context, 'Access page in browser')),
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: () => controller.restart(),
                        icon: const Icon(Icons.restart_alt_rounded, size: 17),
                        label: Text(tr(context, 'Restart')),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: BColor.red,
                          side: BorderSide(color: BColor.red.withValues(alpha: 0.5)),
                        ),
                        onPressed: () => controller.stop(),
                        icon: const Icon(Icons.stop_rounded, size: 18),
                        label: Text(tr(context, 'Stop')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _HostCard(controller: controller),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, this.color});

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: color ?? BColor.text)),
          const SizedBox(height: 3),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: BColor.dim)),
        ],
      ),
    );
  }
}

class _HostCard extends StatelessWidget {
  const _HostCard({required this.controller});

  final GatewayController controller;

  @override
  Widget build(BuildContext context) {
    final host = controller.host;
    final connected = host?.connected == true;
    return DCard(
      title: tr(context, 'Phone as host'),
      subtitle: tr(context, 'Reverse control: a phone in host mode lets the PC agent work with it.'),
      leadingIcon: Icons.phonelink_setup_rounded,
      trailing: DStatusPill(
        label: connected ? tr(context, 'Connected') : tr(context, 'Not connected'),
        color: connected ? BColor.green : BColor.muted,
      ),
      child: !connected
          ? Text(tr(context, 'No phone is connected as a host.'), style: TextStyle(fontSize: 13, color: BColor.dim))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DKeyValue(label: tr(context, 'Device'), value: host!.deviceName.isEmpty ? '—' : host.deviceName),
                DKeyValue(label: tr(context, 'Platform'), value: host.platform.isEmpty ? '—' : host.platform),
                if (host.connectedAt != null) DKeyValue(label: tr(context, 'Connected at'), value: formatDateTime(host.connectedAt!), mono: true),
                if (host.capabilities.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final c in host.capabilities) DChip(c, mono: true)]),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: BColor.red,
                        side: BorderSide(color: BColor.red.withValues(alpha: 0.5)),
                      ),
                      onPressed: () async {
                        try {
                          await controller.disconnectHost();
                          if (context.mounted) showDSnack(context, tr(context, 'Host phone disconnected'));
                        } catch (e) {
                          if (context.mounted) showDSnack(context, tr(context, 'Could not disconnect the host'), error: true);
                        }
                      },
                      icon: const Icon(Icons.link_off_rounded, size: 17),
                      label: Text(tr(context, 'Disconnect host')),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// Shows an update banner when GitHub Releases has a newer desktop build.
class _DesktopUpdateNotice extends StatelessWidget {
  const _DesktopUpdateNotice({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final u = DesktopUpdater.instance;
    return ListenableBuilder(
      listenable: u,
      builder: (context, _) {
        final r = u.release;
        if (u.phase != DesktopUpdatePhase.available || r == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DNotice(
            icon: Icons.system_update_alt_rounded,
            color: BColor.accent,
            text: '${tr(context, 'Update available')}: ${r.version}',
            action: TextButton(onPressed: onOpenSettings, child: Text(tr(context, 'Open settings'))),
          ),
        );
      },
    );
  }
}
