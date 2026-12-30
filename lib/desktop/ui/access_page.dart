import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_models.dart';
import '../gateway_controller.dart';
import 'access_widgets.dart';
import 'desktop_kit.dart';
import 'error_text.dart';
import 'format.dart';
import 'stopped_state.dart';

class _DeviceUi {
  _DeviceUi(this.scopes);
  final Set<String> scopes;
  bool dirty = false;
}

class AccessPage extends StatefulWidget {
  const AccessPage({super.key, required this.controller});

  final GatewayController controller;

  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> {
  final Map<String, _DeviceUi> _devices = {};
  final Set<String> _busy = {};

  void _sync(Overview o) {
    for (final d in o.devices) {
      final ui = _devices[d.id];
      if (ui == null) {
        _devices[d.id] = _DeviceUi(d.scopes.toSet());
      } else if (!ui.dirty && !sameScopeSet(ui.scopes, d.scopes)) {
        ui.scopes
          ..clear()
          ..addAll(d.scopes);
      }
    }
    _devices.removeWhere((id, _) => !o.devices.any((d) => d.id == id));
  }

  Future<void> _save(DeviceInfo d, _DeviceUi ui) async {
    if (_busy.contains(d.id)) return;
    setState(() => _busy.add(d.id));
    try {
      await widget.controller.saveScopes(d.id, orderedScopes(ui.scopes));
      ui.dirty = false;
      if (mounted) showDSnack(context, tr(context, 'Permissions saved'));
    } catch (e) {
      if (mounted) showDSnack(context, dError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(d.id));
    }
  }

  Future<void> _revoke(DeviceInfo d) async {
    if (_busy.contains(d.id)) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'Revoke access?'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(
            tr(ctx, '${d.name} will be signed out and forgotten on this PC. It will need the password and your approval again.'),
            style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BColor.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr(ctx, 'Revoke')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(d.id));
    try {
      await widget.controller.revoke(d.id);
      _devices.remove(d.id);
      if (mounted) showDSnack(context, tr(context, 'Access revoked'));
    } catch (e) {
      if (mounted) showDSnack(context, dError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(d.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = DPageHeader(
      title: tr(context, 'Access'),
      subtitle: tr(context, 'Requests waiting for your answer and the devices that are allowed to control this PC.'),
    );
    if (!widget.controller.running) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          DStoppedState(
            controller: widget.controller,
            title: tr(context, 'Gateway is stopped'),
            text: tr(context, 'Start the gateway to approve requests and manage devices.'),
          ),
        ],
      );
    }
    final o = widget.controller.overview;
    if (o == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: BColor.accent))),
          ),
        ],
      );
    }
    _sync(o);
    final pending = o.activePending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        DStack(
          gap: 16,
          children: [
            if (pending.isNotEmpty) ...[
              DSectionTitle(tr(context, 'Access requests')),
              PendingRequestsPanel(controller: widget.controller),
            ],
            DSectionTitle(tr(context, 'Devices')),
            if (o.devices.isEmpty)
              DEmptyState(
                icon: Icons.devices_other_rounded,
                title: tr(context, 'No approved devices yet'),
                text: tr(context, 'Connect from the phone, enter the password and approve the request. The device appears here with its permissions.'),
              )
            else
              for (final d in o.devices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _DeviceCard(
                    device: d,
                    scopes: o.scopes,
                    ui: _devices[d.id]!,
                    busy: _busy.contains(d.id),
                    onChanged: () => setState(() {}),
                    onSave: () => _save(d, _devices[d.id]!),
                    onRevoke: () => _revoke(d),
                  ),
                ),
          ],
        ),
      ],
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.scopes,
    required this.ui,
    required this.busy,
    required this.onChanged,
    required this.onSave,
    required this.onRevoke,
  });

  final DeviceInfo device;
  final List<ScopeInfo> scopes;
  final _DeviceUi ui;
  final bool busy;
  final VoidCallback onChanged;
  final VoidCallback onSave;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final lastSeen = device.lastSeenAt != null ? formatDateTime(device.lastSeenAt!) : '—';
    final lastIp = device.lastSeenIp.isNotEmpty ? ' (${device.lastSeenIp})' : '';
    final approved = device.createdAt != null
        ? '${formatDateTime(device.createdAt!)}${device.createdIp.isNotEmpty ? ' (${device.createdIp})' : ''}'
        : '';
    final meta = [
      if (device.platform.isNotEmpty) device.platform,
      '${tr(context, 'Last seen')}: $lastSeen$lastIp',
      if (approved.isNotEmpty) '${tr(context, 'Approved')}: $approved',
      if (!device.remembered && device.expiresAt != null) '${tr(context, 'Expires at')}: ${formatDateTime(device.expiresAt!)}',
    ].join(' · ');
    final canSave = ui.dirty && ui.scopes.isNotEmpty && !busy;
    return DCard(
      title: device.name,
      subtitle: meta,
      trailing: DStatusPill(
        label: device.remembered ? tr(context, 'Remembered') : tr(context, 'Session'),
        color: device.remembered ? BColor.green : BColor.amber,
        icon: device.remembered ? Icons.key_rounded : Icons.schedule_rounded,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              DChip('ID ${device.id}', mono: true),
              if (device.scopes.isNotEmpty) DChip('${device.scopes.length} / ${kAllScopeOrder.length} ${tr(context, 'permissions')}', mono: true),
            ],
          ),
          const SizedBox(height: 12),
          ScopeSelector(
            scopes: scopes,
            selected: ui.scopes,
            enabled: !busy,
            onChanged: (next) {
              ui.scopes
                ..clear()
                ..addAll(next);
              ui.dirty = true;
              onChanged();
            },
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  device.remembered
                      ? tr(context, 'Remembered devices sign in with their own key; the password is not needed.')
                      : tr(context, 'Session devices sign in until they expire or the gateway restarts.'),
                  style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: BColor.red,
                  side: BorderSide(color: BColor.red.withValues(alpha: 0.5)),
                ),
                onPressed: busy ? null : onRevoke,
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
                label: Text(tr(context, 'Revoke access')),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: canSave ? onSave : null,
                icon: busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_rounded, size: 17),
                label: Text(tr(context, 'Save permissions')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
