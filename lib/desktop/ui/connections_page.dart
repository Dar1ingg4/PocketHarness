import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_models.dart';
import '../gateway_controller.dart';
import 'desktop_kit.dart';
import 'error_text.dart';
import 'stopped_state.dart';

class ConnectionsPage extends StatelessWidget {
  const ConnectionsPage({super.key, required this.controller});

  final GatewayController controller;

  @override
  Widget build(BuildContext context) {
    final net = controller.net;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DPageHeader(
          title: tr(context, 'Connections'),
          subtitle: tr(context, 'Where the phone can reach this PC: Tailscale and Wi-Fi. Addresses are live; switch a variant off to stop listening on it.'),
        ),
        if (!controller.running)
          DStoppedState(
            controller: controller,
            title: tr(context, 'Gateway is stopped'),
            text: tr(context, 'Start the gateway to see and switch the Tailscale and Wi-Fi addresses.'),
          )
        else if (net == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: BColor.accent))),
          )
        else
          DStack(
            gap: 14,
            children: [
              if (net.isLegacy)
                DNotice(
                  icon: Icons.info_outline_rounded,
                  color: BColor.amber,
                  text: tr(context, 'The gateway was started with --host (${net.legacyHost ?? ''}); restart it without --host to switch connections here.'),
                ),
              for (final v in net.variants) _VariantCard(controller: controller, variant: v),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  tr(context, 'The list refreshes automatically. A condition with a cross explains what is missing on this PC.'),
                  style: TextStyle(fontSize: 12.5, color: BColor.muted),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _VariantCard extends StatelessWidget {
  const _VariantCard({required this.controller, required this.variant});

  final GatewayController controller;
  final NetVariant variant;

  String _stateText(BuildContext context) {
    switch (variant.state) {
      case 'ok':
        return tr(context, 'Active');
      case 'off':
        return tr(context, 'Turned off');
      default:
        return tr(context, 'Unavailable');
    }
  }

  Color _stateColor() {
    switch (variant.state) {
      case 'ok':
        return BColor.green;
      case 'off':
        return BColor.muted;
      default:
        return BColor.red;
    }
  }

  Future<void> _toggle(BuildContext context, bool on) async {
    try {
      await controller.setNet(variant.id, on);
    } catch (e) {
      if (context.mounted) showDSnack(context, dError(context, e), error: true);
    }
  }

  Future<void> _fixFirewall(BuildContext context) async {
    try {
      await controller.openFirewall();
      if (context.mounted) showDSnack(context, tr(context, 'Firewall rule added. The condition turns green in a few seconds.'));
    } catch (e) {
      if (context.mounted) showDSnack(context, dError(context, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stateText = _stateText(context);
    final stateColor = _stateColor();
    final hasAddress = variant.hostPort != null && variant.hostPort!.isNotEmpty;
    return DCard(
      title: variant.label,
      subtitle: variant.interfaceName == null || variant.interfaceName!.isEmpty
          ? null
          : variant.interfaceName,
      leadingIcon: variant.id == 'tailscale' ? Icons.hub_outlined : Icons.wifi_rounded,
      borderColor: variant.state == 'unavailable' && variant.enabled ? BColor.red.withValues(alpha: 0.4) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DStatusPill(label: stateText, color: stateColor),
          const SizedBox(width: 10),
          Tooltip(
            message: variant.enabled ? tr(context, 'Turn off this listener') : tr(context, 'Turn on this listener'),
            child: Switch(
              value: variant.enabled,
              onChanged: (v) => _toggle(context, v),
              activeThumbColor: Colors.white,
              activeTrackColor: BColor.accent,
              inactiveThumbColor: BColor.dim,
              inactiveTrackColor: BColor.chip,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: hasAddress
                    ? DAddressBox(value: variant.hostPort!, large: true, copyLabel: tr(context, 'Copy address'))
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
                        decoration: BoxDecoration(
                          color: BColor.codeBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: BColor.border),
                        ),
                        child: Text(tr(context, 'No address right now'), style: TextStyle(fontSize: 13.5, color: BColor.muted)),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < variant.conditions.length; i++)
            DCheckRow(index: i + 1, ok: variant.conditions[i].ok, text: variant.conditions[i].text),
          if (variant.hasFirewallFix) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: controller.firewallBusy ? null : () => _fixFirewall(context),
                  icon: controller.firewallBusy
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.shield_outlined, size: 17),
                  label: Text(controller.firewallBusy ? tr(context, 'Waiting for the administrator prompt…') : tr(context, 'Allow in Windows Firewall')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr(context, 'Windows asks for administrator confirmation on this PC.'),
                    style: TextStyle(fontSize: 12.5, color: BColor.dim),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
