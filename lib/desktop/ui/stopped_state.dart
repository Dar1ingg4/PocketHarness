import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../gateway_controller.dart';
import 'desktop_kit.dart';

/// Shown on pages that need a running gateway.
class DStoppedState extends StatelessWidget {
  const DStoppedState({super.key, required this.controller, required this.title, required this.text, this.action});

  final GatewayController controller;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final busy = controller.phase == GatewayPhase.starting;
    return DEmptyState(
      icon: Icons.power_settings_new_rounded,
      title: title,
      text: text,
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (action != null) ...[action!, const SizedBox(width: 10)],
          FilledButton.icon(
            onPressed: busy || controller.phase != GatewayPhase.stopped ? null : () => controller.start(),
            icon: busy
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.play_arrow_rounded, size: 18),
            label: Text(tr(context, 'Start gateway')),
          ),
        ],
      ),
    );
  }
}

/// Error line under a title when the last gateway action failed.
class DErrorNotice extends StatelessWidget {
  const DErrorNotice({super.key, required this.text, this.onDismiss});

  final String text;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return DNotice(
      icon: Icons.error_outline_rounded,
      color: BColor.red,
      text: text,
      trailing: onDismiss == null ? null : DIconButton(icon: Icons.close_rounded, tooltip: tr(context, 'Dismiss'), onPressed: onDismiss, size: 26, iconSize: 15),
    );
  }
}
