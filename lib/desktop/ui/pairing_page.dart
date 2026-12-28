import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_models.dart';
import '../gateway_controller.dart';
import 'desktop_kit.dart';
import 'desktop_nav.dart';
import 'error_text.dart';
import 'format.dart';
import 'stopped_state.dart';

/// One-time pairing code, QR codes and addresses for every reachable network.
class PairingPage extends StatefulWidget {
  const PairingPage({super.key, required this.controller, required this.onNavigate});

  final GatewayController controller;
  final ValueChanged<DesktopSection> onNavigate;

  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {
  PairPayload? _payload;
  DateTime _fetchedAt = DateTime.now();
  String? _error;
  bool _loading = true;
  bool _busy = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await widget.controller.fetchPair(refresh: refresh);
      if (!mounted) return;
      setState(() {
        _payload = p;
        _fetchedAt = DateTime.now();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = dError(context, e);
        _loading = false;
      });
    }
  }

  Future<void> _newCode() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final p = await widget.controller.newPairCode();
      if (!mounted) return;
      setState(() {
        _payload = p;
        _fetchedAt = DateTime.now();
        _error = null;
      });
    } catch (e) {
      if (mounted) showDSnack(context, dError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Milliseconds left for the shown code, compensated for clock skew between
  /// the PC gateway's serverTime and this app.
  int _remainingMs() {
    final code = _payload?.code;
    if (code == null) return 0;
    final elapsed = DateTime.now().difference(_fetchedAt).inMilliseconds;
    return code.expiresAt - (_payload!.serverTime + elapsed);
  }

  @override
  Widget build(BuildContext context) {
    final header = DPageHeader(
      title: tr(context, 'Pairing'),
      subtitle: tr(context, 'Scan a QR code with the PocketHarness app or type the address and the one-time code by hand.'),
    );
    if (!widget.controller.running) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          DStoppedState(
            controller: widget.controller,
            title: tr(context, 'Gateway is stopped'),
            text: tr(context, 'Start the gateway to create a one-time pairing code.'),
          ),
        ],
      );
    }
    final payload = _payload;
    if (_loading && payload == null) {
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
    if (payload == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          DNotice(
            icon: Icons.error_outline_rounded,
            color: BColor.red,
            text: _error ?? tr(context, 'Could not load the pairing data'),
            action: OutlinedButton(onPressed: () => _load(), child: Text(tr(context, 'Retry'))),
          ),
        ],
      );
    }
    final remaining = _remainingMs();
    final expired = remaining <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        DStack(
          gap: 14,
          children: [
            _CodeCard(payload: payload, remaining: remaining, expired: expired, busy: _busy, onNewCode: _newCode),
            if (payload.addresses.isEmpty)
              DEmptyState(
                icon: Icons.wifi_off_rounded,
                title: tr(context, 'No reachable addresses'),
                text: tr(context, 'Turn on Wi-Fi or Tailscale in Connections, then come back here.'),
                action: OutlinedButton(
                  onPressed: () => widget.onNavigate(DesktopSection.connections),
                  child: Text(tr(context, 'Open connections')),
                ),
              )
            else
              for (final a in payload.addresses) _AddressCard(address: a),
          ],
        ),
      ],
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.payload, required this.remaining, required this.expired, required this.busy, required this.onNewCode});

  final PairPayload payload;
  final int remaining;
  final bool expired;
  final bool busy;
  final VoidCallback onNewCode;

  @override
  Widget build(BuildContext context) {
    final code = payload.code?.code ?? '';
    return DCard(
      title: tr(context, 'One-time code'),
      subtitle: tr(context, 'The code works for one device and expires in 5 minutes.'),
      leadingIcon: Icons.pin_outlined,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DStatusPill(
            label: expired ? tr(context, 'Code expired') : formatCountdown(remaining),
            color: expired ? BColor.amber : BColor.green,
            icon: expired ? Icons.hourglass_bottom_rounded : Icons.timer_outlined,
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: busy ? null : onNewCode,
            icon: busy
                ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded, size: 16),
            label: Text(tr(context, 'New code')),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            decoration: BoxDecoration(
              color: BColor.codeBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BColor.border),
            ),
            child: SelectableText(
              code.isEmpty ? '—' : code,
              style: monoStyle(size: 28, weight: FontWeight.w700, color: expired ? BColor.muted : BColor.text).copyWith(letterSpacing: 3),
            ),
          ),
          const SizedBox(width: 8),
          if (!expired && code.isNotEmpty)
            DIconButton(icon: Icons.copy_rounded, tooltip: tr(context, 'Copy code'), onPressed: () => copyToClipboard(context, code), size: 36),
          const Spacer(),
          Expanded(
            flex: 3,
            child: Text(
              tr(context, 'On the phone choose Connect, then scan the QR code or enter the IP address, the port and this code.'),
              style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address});

  final PairAddress address;

  @override
  Widget build(BuildContext context) {
    return DCard(
      title: address.label,
      subtitle: address.uri.isEmpty ? null : tr(context, 'QR code and manual connection for this network.'),
      leadingIcon: address.kind == 'tailscale' ? Icons.hub_outlined : Icons.wifi_rounded,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: QrImageView(
              data: address.uri,
              version: QrVersions.auto,
              size: 176,
              backgroundColor: Colors.white,
              padding: EdgeInsets.zero,
              eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Color(0xFF14191D)),
              dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Color(0xFF14191D)),
              semanticsLabel: tr(context, 'Pairing QR code'),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DAddressBox(value: address.hostPort, large: true, copyLabel: tr(context, 'Copy address')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: DKeyValue(label: tr(context, 'IP address'), value: address.address, mono: true)),
                    Expanded(child: DKeyValue(label: tr(context, 'Port'), value: '${address.port}', mono: true)),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => copyToClipboard(context, address.hostPort),
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: Text(tr(context, 'Copy address')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => copyToClipboard(context, address.uri),
                      icon: const Icon(Icons.link_rounded, size: 16),
                      label: Text(tr(context, 'Copy pairing link')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
