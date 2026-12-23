import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../models.dart';
import '../theme.dart';

/// Bionic-style send-queue panel shown above the composer: the messages that
/// will be sent after the current turn, with Send now / Steer / Edit / Delete.
class QueuePanel extends StatelessWidget {
  const QueuePanel({
    super.key,
    required this.items,
    required this.expanded,
    required this.canAct,
    required this.working,
    required this.onToggle,
    this.busyId,
    this.busyAction,
    this.onSendNow,
    this.onSteer,
    this.onEdit,
    this.onRemove,
    this.onMoveUp,
    this.onMoveDown,
  });

  final List<QueueItem> items;
  final bool expanded;
  final bool canAct;
  final bool working;
  final VoidCallback onToggle;

  /// Id of the item with an action in flight, and which action it is.
  final String? busyId;
  final String? busyAction;
  final void Function(QueueItem item)? onSendNow;
  final void Function(QueueItem item)? onSteer;
  final void Function(QueueItem item)? onEdit;
  final void Function(QueueItem item)? onRemove;
  final void Function(QueueItem item)? onMoveUp;
  final void Function(QueueItem item)? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final normalIds = items.where((x) => !x.isScheduled).map((x) => x.id).toList();
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  Icon(Icons.low_priority_rounded, size: 16, color: BColor.accent),
                  const SizedBox(width: 6),
                  Text(
                    'Queued · ${items.length}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.text),
                  ),
                  const SizedBox(width: 8),
                  if (working)
                    Expanded(
                      child: Text(
                        'Sent after the current turn',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: BColor.muted),
                      ),
                    )
                  else
                    const Spacer(),
                  Icon(
                    expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 18,
                    color: BColor.dim,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 210),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _QueueTile(
                          item: item,
                          canAct: canAct,
                          busy: busyId == item.id,
                          busyAction: busyId == item.id ? busyAction : null,
                          onSendNow: onSendNow,
                          onSteer: onSteer,
                          onEdit: onEdit,
                          onRemove: onRemove,
                          onMoveUp: onMoveUp,
                          onMoveDown: onMoveDown,
                          normalIndex: normalIds.indexOf(item.id),
                          normalCount: normalIds.length,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QueueTile extends StatelessWidget {
  const _QueueTile({
    required this.item,
    required this.canAct,
    required this.busy,
    required this.busyAction,
    this.onSendNow,
    this.onSteer,
    this.onEdit,
    this.onRemove,
    this.onMoveUp,
    this.onMoveDown,
    this.normalIndex = -1,
    this.normalCount = 0,
  });

  final QueueItem item;
  final bool canAct;
  final bool busy;
  final String? busyAction;
  final void Function(QueueItem item)? onSendNow;
  final void Function(QueueItem item)? onSteer;
  final void Function(QueueItem item)? onEdit;
  final void Function(QueueItem item)? onRemove;
  final void Function(QueueItem item)? onMoveUp;
  final void Function(QueueItem item)? onMoveDown;

  /// Position among the non-scheduled queue items (-1 for scheduled ones).
  final int normalIndex;
  final int normalCount;

  @override
  Widget build(BuildContext context) {
    final text = item.text.trim();
    final locked = busy;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 4),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isSteering ? BColor.accent.withValues(alpha: 0.55) : BColor.borderHi,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    text.isEmpty ? (item.hasAttachments ? '(attachments only)' : '(empty)') : text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1.3, color: BColor.text),
                  ),
                ),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(left: 8, top: 2),
                    child: SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              if (item.isSteering) _Tag(icon: Icons.bolt_rounded, label: 'Steering', color: BColor.accent),
              if (item.isScheduled) _Tag(icon: Icons.schedule_rounded, label: 'Scheduled', color: BColor.amber),
              if (item.hasAttachments)
                _Tag(icon: Icons.attach_file_rounded, label: '${item.attachments}', color: BColor.dim),
              const Spacer(),
              if (canAct) ...[
                if (!item.isScheduled && normalIndex >= 0 && normalCount > 1) ...[
                  _QueueIconButton(
                    key: ValueKey('queue-up-${item.id}'),
                    tooltip: tr(context, 'Move up'),
                    icon: Icons.keyboard_arrow_up_rounded,
                    onTap: locked || item.hasAttachments || normalIndex == 0 || onMoveUp == null
                        ? null
                        : () => onMoveUp!(item),
                  ),
                  _QueueIconButton(
                    key: ValueKey('queue-down-${item.id}'),
                    tooltip: tr(context, 'Move down'),
                    icon: Icons.keyboard_arrow_down_rounded,
                    onTap: locked || item.hasAttachments || normalIndex >= normalCount - 1 || onMoveDown == null
                        ? null
                        : () => onMoveDown!(item),
                  ),
                ],
                if (!item.hasAttachments)
                  _QueueTextButton(
                    key: ValueKey('queue-sendnow-${item.id}'),
                    label: 'Send now',
                    icon: Icons.skip_next_rounded,
                    onTap: locked ? null : (onSendNow == null ? null : () => onSendNow!(item)),
                    busy: busyAction == 'send',
                  ),
                _QueueIconButton(
                  key: ValueKey('queue-steer-${item.id}'),
                  tooltip: tr(context, item.isSteering ? 'Cancel steering' : 'Steer after tools'),
                  icon: item.isSteering ? Icons.bolt_rounded : Icons.bolt_outlined,
                  color: item.isSteering ? BColor.accent : BColor.dim,
                  onTap: locked ? null : (onSteer == null ? null : () => onSteer!(item)),
                ),
                _QueueIconButton(
                  key: ValueKey('queue-edit-${item.id}'),
                  tooltip: tr(context, item.hasAttachments ? 'Edit from the PC (message has attachments)' : 'Edit queued message'),
                  icon: Icons.edit_outlined,
                  onTap: locked || item.hasAttachments ? null : (onEdit == null ? null : () => onEdit!(item)),
                ),
                _QueueIconButton(
                  key: ValueKey('queue-delete-${item.id}'),
                  tooltip: tr(context, 'Remove from queue'),
                  icon: Icons.delete_outline_rounded,
                  onTap: locked ? null : (onRemove == null ? null : () => onRemove!(item)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: color)),
        ],
      ),
    );
  }
}

class _QueueTextButton extends StatelessWidget {
  const _QueueTextButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? BColor.muted : BColor.accent;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: color))
            else
              Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: color)),
          ],
        ),
      ),
    );
  }
}

class _QueueIconButton extends StatelessWidget {
  const _QueueIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.color,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(icon, size: 17, color: onTap == null ? BColor.muted : (color ?? BColor.dim)),
        ),
      ),
    );
  }
}

/// Local label for a delayed send: `14:30`, `Tomorrow 09:00` or `24.12 09:00`.
String formatScheduleTime(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final hh = t.hour.toString().padLeft(2, '0');
  final mm = t.minute.toString().padLeft(2, '0');
  if (t.year == n.year && t.month == n.month && t.day == n.day) return '$hh:$mm';
  final tomorrow = DateTime(n.year, n.month, n.day).add(const Duration(days: 1));
  if (t.year == tomorrow.year && t.month == tomorrow.month && t.day == tomorrow.day) return 'Tomorrow $hh:$mm';
  return '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')} $hh:$mm';
}

/// Panels of delayed sends stored on the PC (they fire even when the phone is
/// offline). Each row can be cancelled.
class ScheduledPanel extends StatelessWidget {
  const ScheduledPanel({
    super.key,
    required this.items,
    required this.canAct,
    this.busyId,
    this.onCancel,
  });

  final List<ScheduledMessage> items;
  final bool canAct;
  final String? busyId;
  final void Function(ScheduledMessage item)? onCancel;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    return Container(
      key: const ValueKey('scheduled-panel'),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                Icon(Icons.schedule_send_rounded, size: 16, color: BColor.amber),
                const SizedBox(width: 6),
                Text(
                  'Scheduled · ${items.length}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.text),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sent by the PC at the set time',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: BColor.muted),
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 150),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in items)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.fromLTRB(10, 7, 4, 7),
                      decoration: BoxDecoration(
                        color: BColor.panelHi,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: BColor.amber.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Text(
                            formatScheduleTime(item.sendAtTime, now: now),
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: BColor.amber),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item.text.trim().isEmpty
                                  ? (item.attachments > 0 ? '(attachments only)' : '(empty)')
                                  : item.text.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.8, color: BColor.text),
                            ),
                          ),
                          if (item.attachments > 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Icon(Icons.attach_file_rounded, size: 13, color: BColor.dim),
                            ),
                          if (canAct)
                            _QueueIconButton(
                              key: ValueKey('scheduled-cancel-${item.id}'),
                              tooltip: tr(context, 'Cancel scheduled send'),
                              icon: Icons.close_rounded,
                              onTap: busyId == item.id || onCancel == null ? null : () => onCancel!(item),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
