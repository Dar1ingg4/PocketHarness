import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../outbox.dart';
import '../theme.dart';

/// Offline outbox shown above the composer: messages written while the PC
/// was unreachable. They are sent automatically when the connection is back;
/// a message can also be deleted before that.
class OutboxPanel extends StatelessWidget {
  const OutboxPanel({
    super.key,
    required this.items,
    required this.expanded,
    required this.sending,
    required this.onToggle,
    required this.onRemove,
    this.busyId,
  });

  final List<OutboxItem> items;
  final bool expanded;

  /// A flush is running right now (connection is back and the messages are
  /// being delivered).
  final bool sending;
  final VoidCallback onToggle;
  final void Function(OutboxItem item) onRemove;
  final String? busyId;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('outbox-panel'),
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: BColor.amber.withValues(alpha: 0.45)),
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
                  Icon(sending ? Icons.cloud_upload_rounded : Icons.cloud_off_rounded, size: 16, color: BColor.amber),
                  const SizedBox(width: 6),
                  Text(
                    sending ? 'Sending ${items.length}…' : 'Waiting for connection · ${items.length}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.text),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sent automatically when the PC is reachable again',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: BColor.muted),
                    ),
                  ),
                  Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: BColor.dim),
                ],
              ),
            ),
          ),
          if (expanded)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _OutboxTile(
                          item: item,
                          busy: sending || busyId == item.id,
                          onRemove: () => onRemove(item),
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

class _OutboxTile extends StatelessWidget {
  const _OutboxTile({required this.item, required this.busy, required this.onRemove});

  final OutboxItem item;
  final bool busy;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final text = item.text.trim();
    final att = item.attachments.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 6),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BColor.borderHi),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text.isEmpty ? (att > 0 ? '(attachments only)' : '(empty)') : text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.3, color: BColor.text),
                ),
                if (att > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.attach_file_rounded, size: 12, color: BColor.dim),
                        const SizedBox(width: 3),
                        Text('$att', style: TextStyle(fontSize: 11, color: BColor.dim)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (busy)
            const Padding(
              padding: EdgeInsets.only(left: 6, right: 6, top: 2),
              child: SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          IconButton(
            key: ValueKey('outbox-remove-${item.id}'),
            tooltip: 'Delete',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: BColor.dim),
            onPressed: busy ? null : onRemove,
          ),
        ],
      ),
    );
  }
}
