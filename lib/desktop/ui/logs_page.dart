import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_models.dart';
import '../gateway_controller.dart';
import 'desktop_kit.dart';
import 'format.dart';

/// Gateway process output and the security audit log.
class LogsPage extends StatefulWidget {
  const LogsPage({super.key, required this.controller});

  final GatewayController controller;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.watchAudit = true;
    widget.controller.refreshAudit();
  }

  @override
  void dispose() {
    widget.controller.watchAudit = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final logs = ctrl.logs;
    final audit = ctrl.audit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DPageHeader(
          title: tr(context, 'Logs'),
          subtitle: tr(context, 'Live output of the gateway process and the security events stored on this PC.'),
        ),
        DStack(
          gap: 14,
          children: [
            DCard(
              title: tr(context, 'Gateway output'),
              leadingIcon: Icons.terminal_rounded,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: logs.isEmpty ? null : () => copyToClipboard(context, logs.join('\n')),
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: Text(tr(context, 'Copy')),
                  ),
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: logs.isEmpty ? null : ctrl.clearLogs,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                    label: Text(tr(context, 'Clear')),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 16),
              child: Container(
                height: 300,
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: BColor.codeBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BColor.border),
                ),
                child: logs.isEmpty
                    ? Center(child: Text(tr(context, 'No gateway output yet'), style: TextStyle(fontSize: 13, color: BColor.muted)))
                    : SingleChildScrollView(
                        reverse: true,
                        child: SelectableText(
                          logs.join('\n'),
                          style: monoStyle(size: 12, color: BColor.text).copyWith(height: 1.45),
                        ),
                      ),
              ),
            ),
            DCard(
              title: tr(context, 'Security log'),
              subtitle: tr(context, 'Newest first: sign-ins, approvals, revocations and password changes. Secrets are never written here.'),
              leadingIcon: Icons.receipt_long_outlined,
              trailing: TextButton.icon(
                onPressed: ctrl.running ? () => ctrl.refreshAudit() : null,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(tr(context, 'Refresh')),
              ),
              child: !ctrl.running
                  ? Text(tr(context, 'Start the gateway to see its security events.'), style: TextStyle(fontSize: 13, color: BColor.dim))
                  : audit.isEmpty
                      ? Text(tr(context, 'No security events yet.'), style: TextStyle(fontSize: 13, color: BColor.dim))
                      : Column(
                          children: [
                            for (var i = 0; i < audit.length && i < 80; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              _AuditRow(event: audit[i]),
                            ],
                          ],
                        ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.event});

  final AuditEvent event;

  Color _typeColor() {
    final t = event.type;
    if (t.contains('denied') || t.contains('revoked') || t.contains('fail') || t.contains('blocked')) return BColor.red;
    if (t.contains('approved') || t.contains('created') || t.contains('login.approved')) return BColor.green;
    if (t.contains('stop') || t.contains('password')) return BColor.amber;
    return BColor.dim;
  }

  @override
  Widget build(BuildContext context) {
    final details = auditSummary(event);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 118, child: Text(formatDateTime(event.time), style: monoStyle(size: 11.5, color: BColor.muted))),
          DChip(event.type, mono: true, color: _typeColor()),
          const SizedBox(width: 10),
          Expanded(
            child: details.isEmpty
                ? const SizedBox.shrink()
                : SelectableText(details, style: monoStyle(size: 11.5, color: BColor.dim).copyWith(height: 1.45)),
          ),
        ],
      ),
    );
  }
}
