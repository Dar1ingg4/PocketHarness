import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../control_text.dart';
import '../theme.dart';

/// Bottom sheet that mirrors Bionic's "Command approval settings" menu.
/// Pops with the chosen shell-mode id, or null when dismissed.
class ShellModeSheet extends StatelessWidget {
  const ShellModeSheet({super.key, required this.current});

  /// Current policy id: off | manualReview | autoReview | allowAll.
  final String current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Command approval settings',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
            ),
            const SizedBox(height: 4),
            const Text(
              'How the agent may run shell commands in this chat',
              style: TextStyle(fontSize: 12.5, color: BColor.dim),
            ),
            const SizedBox(height: 12),
            for (final m in kShellModes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _ModeTile(
                  info: m,
                  selected: m.id == current,
                  onTap: () => Navigator.of(context).pop(m.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.info, required this.selected, required this.onTap});

  final ShellModeInfo info;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = info.id == 'allowAll' ? BColor.amber : BColor.accent;
    return Material(
      color: selected ? accent.withValues(alpha: 0.12) : BColor.panelHi,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? accent.withValues(alpha: 0.6) : BColor.borderHi),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? accent : BColor.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      info.label,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      info.description,
                      style: const TextStyle(fontSize: 12.5, height: 1.3, color: BColor.dim),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
