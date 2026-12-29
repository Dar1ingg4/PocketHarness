import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../models.dart';
import '../theme.dart';

IconData slashCommandIcon(SlashCommand c) {
  switch (c.id) {
    case 'compact':
      return Icons.compress_rounded;
    case 'archive':
      return Icons.archive_outlined;
    case 'fork':
      return Icons.call_split_rounded;
    case 'code-review':
      return Icons.rate_review_outlined;
    case 'security-review':
      return Icons.security_rounded;
    case 'rename':
      return Icons.drive_file_rename_outline_rounded;
    case 'create-skill':
      return Icons.auto_awesome_outlined;
    case 'install-skill':
      return Icons.download_for_offline_outlined;
    case 'clear':
      return Icons.delete_sweep_outlined;
    case 'context':
      return Icons.data_usage_rounded;
    case 'usage':
      return Icons.insights_outlined;
    case 'init':
      return Icons.note_add_outlined;
    case 'mcp':
      return Icons.hub_outlined;
    case 'doctor':
      return Icons.health_and_safety_outlined;
    case 'resume':
      return Icons.play_circle_outline_rounded;
  }
  return Icons.terminal_rounded;
}

/// The "/" command menu shown above the composer (mirrors Bionic's composer
/// suggestions). Two states:
///   * suggestions — filtered commands, tap one to put it into the composer;
///   * active      — a built-in command is typed (e.g. "/compact"): explains
///     what Send will do, because Bionic runs it as a command, not as a message.
class SlashCommandPanel extends StatelessWidget {
  const SlashCommandPanel({
    super.key,
    this.commands = const [],
    this.query = '',
    this.active,
    this.activeArgs = '',
    this.loading = false,
    this.onTap,
  });

  final List<SlashCommand> commands;
  final String query;
  final SlashCommand? active;
  final String activeArgs;
  final bool loading;
  final ValueChanged<SlashCommand>? onTap;

  @override
  Widget build(BuildContext context) {
    final act = active;
    final Widget child;
    if (act != null) {
      child = _ActiveCommand(command: act, args: activeArgs);
    } else if (loading) {
      child = Padding(
        padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 10),
            Text('Loading commands…', style: TextStyle(fontSize: 13, color: BColor.dim)),
          ],
        ),
      );
    } else {
      child = ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 316),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: commands.length,
          separatorBuilder: (_, _) => Divider(height: 1, color: BColor.border),
          itemBuilder: (context, i) {
            final c = commands[i];
            return _CommandRow(command: c, onTap: onTap == null ? null : () => onTap!(c));
          },
        ),
      );
    }
    return Container(
      key: const ValueKey('slash-panel'),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: act != null ? BColor.accent.withValues(alpha: 0.55) : BColor.border),
      ),
      child: child,
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({required this.command, this.onTap});

  final SlashCommand command;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('slash-cmd-${command.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
          child: Row(
            children: [
              Icon(slashCommandIcon(command), size: 17, color: BColor.dim),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      command.label,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: BColor.text),
                    ),
                    if (command.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          command.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, height: 1.3, color: BColor.dim),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (command.needsDesktop)
                Tooltip(
                  message: 'Opens in the harness on the PC',
                  child: Icon(Icons.desktop_windows_outlined, size: 15, color: BColor.muted),
                )
              else if (command.takesArgs)
                Icon(Icons.edit_outlined, size: 15, color: BColor.muted)
              else
                Icon(Icons.keyboard_return_rounded, size: 16, color: BColor.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveCommand extends StatelessWidget {
  const _ActiveCommand({required this.command, required this.args});

  final SlashCommand command;
  final String args;

  String get _hint {
    if (command.takesArgs) {
      if (args.isEmpty) return 'Type a ${command.args} and tap Send — e.g. ${command.keyword} Project notes';
      return 'Tap Send to rename this chat to “$args”';
    }
    if (command.needsDesktop) {
      return 'Opens ${command.label} in the harness on the PC — tap Send to open it there';
    }
    return 'Tap Send to run this command in the harness (it is not sent to the model)';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.bolt_rounded, size: 17, color: BColor.accent),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        command.keyword,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: BColor.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        command.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: BColor.text),
                      ),
                    ),
                  ],
                ),
                if (command.description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      command.description,
                      style: TextStyle(fontSize: 12.5, height: 1.3, color: BColor.dim),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    _hint,
                    style: TextStyle(fontSize: 12, height: 1.35, color: BColor.amber),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
