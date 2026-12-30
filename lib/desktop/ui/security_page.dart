import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../gateway_controller.dart';
import 'desktop_kit.dart';
import 'error_text.dart';
import 'format.dart';
import 'stopped_state.dart';

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key, required this.controller});

  final GatewayController controller;

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final TextEditingController _pw = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pw = _pw.text;
    if (pw.length < 6) {
      setState(() => _error = tr(context, 'Password must be at least 6 characters'));
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.setPassword(pw);
      _pw.clear();
      if (mounted) showDSnack(context, tr(context, 'Password saved'));
    } catch (e) {
      if (mounted) setState(() => _error = dError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(ctx, 'Remove password?'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(
            tr(ctx, 'New devices will not be able to request access until you set a password again. Remembered devices keep working.'),
            style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr(ctx, 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: BColor.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr(ctx, 'Remove')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.controller.clearPassword();
      if (mounted) showDSnack(context, tr(context, 'Password removed'));
    } catch (e) {
      if (mounted) showDSnack(context, dError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = DPageHeader(
      title: tr(context, 'Security'),
      subtitle: tr(context, 'The password guards new devices. Remembered devices sign in with their own keys.'),
    );
    final o = widget.controller.overview;
    if (!widget.controller.running || o == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          DStoppedState(
            controller: widget.controller,
            title: tr(context, 'Gateway is stopped'),
            text: tr(context, 'Start the gateway to manage the remote-control password.'),
          ),
        ],
      );
    }
    final set = o.passwordSet;
    final mkCreated = o.masterKeyCreatedAt;
    final mkRotated = o.masterKeyRotatedAt;
    final mkAgeDays = mkCreated == null
        ? null
        : ((DateTime.now().millisecondsSinceEpoch - mkCreated) / Duration.millisecondsPerDay).floor();
    final mkOld = mkAgeDays != null && mkAgeDays >= 180;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        DStack(
          gap: 14,
          children: [
            DCard(
              title: tr(context, 'Remote-control password'),
              leadingIcon: Icons.lock_outline_rounded,
              trailing: DStatusPill(
                label: set ? tr(context, 'Set') : tr(context, 'Not set'),
                color: set ? BColor.green : BColor.amber,
                icon: set ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    set
                        ? '${tr(context, 'Last changed')}: ${formatDateTime(o.passwordUpdatedAt ?? 0)}'
                        : tr(context, 'No password is set. New devices cannot request access until you set one.'),
                    style: TextStyle(fontSize: 13, height: 1.4, color: set ? BColor.dim : BColor.amber),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pw,
                          obscureText: _obscure,
                          enabled: !_busy,
                          onSubmitted: (_) => _save(),
                          style: TextStyle(fontSize: 13.5, color: BColor.text),
                          decoration: InputDecoration(
                            hintText: tr(context, 'New password (at least 6 characters)'),
                            suffixIcon: IconButton(
                              tooltip: tr(context, _obscure ? 'Show password' : 'Hide password'),
                              icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18, color: BColor.dim),
                              onPressed: () => setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(onPressed: _busy ? null : _save, child: Text(tr(context, 'Save password'))),
                    ],
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_error!, style: TextStyle(fontSize: 12.5, color: BColor.red)),
                    ),
                  if (set)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(foregroundColor: BColor.red),
                          onPressed: _busy ? null : _clear,
                          icon: const Icon(Icons.delete_outline_rounded, size: 16),
                          label: Text(tr(context, 'Remove password')),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            DCard(
              title: tr(context, 'Master key'),
              leadingIcon: Icons.vpn_key_outlined,
              trailing: mkOld
                  ? DStatusPill(label: tr(context, 'Rotation recommended'), color: BColor.amber, icon: Icons.warning_amber_rounded)
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    mkCreated != null
                        ? '${tr(context, 'Created')}: ${formatDateTime(mkCreated)}'
                        : tr(context, 'Master key information is available after the gateway restarts.'),
                    style: TextStyle(fontSize: 13, height: 1.4, color: BColor.dim),
                  ),
                  if (mkRotated != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${tr(context, 'Last rotated')}: ${formatDateTime(mkRotated)}',
                        style: TextStyle(fontSize: 13, height: 1.4, color: BColor.dim),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    mkOld
                        ? tr(context, 'This master key is older than 180 days. Rotate it on this PC with "node bridge.mjs --rotate-master-key"; every remembered device will then have to enter the password and be approved again.')
                        : tr(context, 'The master key stays on this PC and derives the key of every remembered device. Rotating it invalidates all of them.'),
                    style: TextStyle(fontSize: 12.5, height: 1.45, color: mkOld ? BColor.amber : BColor.dim),
                  ),
                ],
              ),
            ),
            DCard(
              title: tr(context, 'How access works'),
              leadingIcon: Icons.shield_outlined,
              child: Column(
                children: [
                  _Step(index: 1, text: tr(context, 'A new phone asks for access by address and password.')),
                  _Step(index: 2, text: tr(context, 'You pick permissions and approve the request here on the PC.')),
                  _Step(index: 3, text: tr(context, 'With Remember this device on, the PC gives the device its own key derived from the master key. The password is no longer needed.')),
                  _Step(index: 4, text: tr(context, 'Revoke access removes that key. The master key itself never signs a device in.')),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: BColor.accentSoft, shape: BoxShape.circle, border: Border.all(color: BColor.accent.withValues(alpha: 0.45))),
            child: Text('$index', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: BColor.accent)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.45, color: BColor.text))),
        ],
      ),
    );
  }
}
