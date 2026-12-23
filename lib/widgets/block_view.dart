import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../api.dart';
import '../theme.dart';
import '../transcript.dart';
import 'markdown.dart';

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
String _str(dynamic v) => v == null ? '' : v.toString();

const _monoStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 12.2,
  height: 1.42,
  color: Color(0xFFD3DCE3),
);

/// Renders one standalone (non-grouped) transcript block coming from the
/// bridge: user messages, approval cards, errors, slash commands.
/// Reasoning, tool calls and sub-session cards live inside [WorkGroupView].
class BlockView extends StatelessWidget {
  const BlockView({
    super.key,
    required this.block,
    required this.client,
    this.onOpenSession,
    this.onCopyText,
  });

  final Map<String, dynamic> block;
  final ApiClient client;
  final void Function(String sessionId)? onOpenSession;

  /// Long-press on a user message copies its text (session screen).
  final void Function(String text)? onCopyText;

  @override
  Widget build(BuildContext context) {
    switch (_str(block['kind'])) {
      case 'user':
        return UserBlockView(block: block, client: client, onCopyText: onCopyText);
      case 'elicitation':
        return ElicitationCard(block: block);
      case 'error':
        return ErrorCard(block: block);
      case 'interrupted':
        return const DividerLabel(label: 'Interrupted');
      case 'slashCommand':
        return SlashCommandView(block: block);
      default:
        return const SizedBox.shrink();
    }
  }
}

// ---------------------------------------------------------------------------
// User message
// ---------------------------------------------------------------------------

class UserBlockView extends StatelessWidget {
  const UserBlockView({super.key, required this.block, required this.client, this.onCopyText});

  final Map<String, dynamic> block;
  final ApiClient client;
  final void Function(String text)? onCopyText;

  @override
  Widget build(BuildContext context) {
    final text = _str(block['text']);
    final chips = _maps(block['chips']);
    final images = _maps(block['images']);
    if (text.isEmpty && chips.isEmpty && images.isEmpty) return const SizedBox.shrink();
    final maxW = MediaQuery.sizeOf(context).width * 0.86;
    final bubble = Container(
      decoration: const BoxDecoration(
        color: BColor.bubble,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(18),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(6),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (chips.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final c in chips) _AttachmentChip(chip: c)],
              ),
            ),
          for (final img in images)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: RemoteImage(
                url: _str(img['url']),
                client: client,
                maxHeight: 230,
              ),
            ),
          if (text.isNotEmpty) AppMarkdown(text),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(48, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxW),
          child: onCopyText != null && text.isNotEmpty
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPress: () => onCopyText!(text),
                  child: bubble,
                )
              : bubble,
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.chip});

  final Map<String, dynamic> chip;

  @override
  Widget build(BuildContext context) {
    final kind = _str(chip['kind']);
    IconData icon;
    String label;
    switch (kind) {
      case 'path':
        final isDir = _str(chip['entryType']) == 'directory';
        icon = isDir ? Icons.folder_outlined : Icons.insert_drive_file_outlined;
        label = _str(chip['path']);
        break;
      case 'attachment':
        icon = Icons.attach_file_rounded;
        final size = (chip['size'] is num) ? formatBytes((chip['size'] as num).toInt()) : '';
        label = size.isEmpty ? _str(chip['name']) : '${_str(chip['name'])} · $size';
        break;
      case 'skill':
        icon = Icons.auto_awesome_outlined;
        label = _str(chip['name']);
        break;
      default:
        icon = Icons.widgets_outlined;
        label = _str(chip['name']);
    }
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(color: BColor.chip, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: BColor.dim),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.2, color: BColor.dim),
            ),
          ),
        ],
      ),
    );
  }
}

class RemoteImage extends StatelessWidget {
  const RemoteImage({super.key, required this.url, required this.client, this.maxHeight = 240});

  final String url;
  final ApiClient client;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    // The bridge reports file links as paths (/api/projects/<pid>/files/<key>):
    // resolve them against the gateway URL or Image.network cannot load them.
    final fullUrl = client.resolveUrl(url);
    if (fullUrl.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: double.infinity),
        child: Image.network(
          fullUrl,
          headers: client.authHeaders,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Container(
              height: 120,
              alignment: Alignment.center,
              color: BColor.codeBg,
              child: const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          },
          errorBuilder: (context, error, stack) => Container(
            padding: const EdgeInsets.all(12),
            color: BColor.codeBg,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.broken_image_outlined, size: 16, color: BColor.muted),
                SizedBox(width: 6),
                Text('Image unavailable', style: TextStyle(fontSize: 12, color: BColor.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Work trace: collapsible group of reasoning + tool calls (like Bionic's
// "Worked for 16s" / "Called 3 tools, read 2 files" sections)
// ---------------------------------------------------------------------------

/// A work-trace group: reasoning, tool calls/results and sub-session cards
/// between two plain-text answers. Collapsed by default; the expanded state
/// is owned by the screen (so it survives new blocks arriving).
class WorkGroupView extends StatelessWidget {
  const WorkGroupView({
    super.key,
    required this.group,
    required this.client,
    required this.expanded,
    required this.onToggle,
    this.working = false,
    this.reasoningExpanded,
    this.onToggleReasoning,
    this.callExpanded,
    this.onToggleCall,
    this.onOpenSession,
  });

  final WorkGroupItem group;
  final ApiClient client;
  final bool expanded;
  final VoidCallback onToggle;

  /// The agent is working on this group right now (spinner in the header).
  final bool working;
  final bool Function(String key)? reasoningExpanded;
  final void Function(String key)? onToggleReasoning;
  final bool Function(String key)? callExpanded;
  final void Function(String key)? onToggleCall;
  final void Function(String sessionId)? onOpenSession;

  @override
  Widget build(BuildContext context) {
    final label = workGroupLabel(group);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: ValueKey('work-toggle:${group.key}'),
            borderRadius: BorderRadius.circular(8),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (working) ...[
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.8, color: BColor.dim),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: BColor.dim),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 17,
                    color: BColor.dim,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.only(left: 2, right: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (group.durationMs != null && group.counts.tools > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 1, bottom: 3),
                      child: Text(
                        workCountsLabel(group.counts),
                        style: const TextStyle(fontSize: 11.5, color: BColor.muted),
                      ),
                    ),
                  for (final e in group.entries) _entry(e),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _entry(WorkEntry e) {
    switch (e.kind) {
      case WorkEntryKind.reasoning:
        return ReasoningTile(
          text: e.text,
          expanded: reasoningExpanded?.call(e.key) ?? false,
          onToggle: () => onToggleReasoning?.call(e.key),
        );
      case WorkEntryKind.toolCall:
      case WorkEntryKind.toolResult:
        return ToolCallTile(
          call: e.call,
          client: client,
          expanded: callExpanded?.call(e.key) ?? false,
          onToggle: () => onToggleCall?.call(e.key),
        );
      case WorkEntryKind.subSession:
        return SubSessionCard(block: e.block, onOpenSession: onOpenSession);
    }
  }
}

class ReasoningTile extends StatelessWidget {
  const ReasoningTile({super.key, required this.text, required this.expanded, required this.onToggle});

  final String text;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Reasoned',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: BColor.dim),
                ),
                const SizedBox(width: 2),
                Icon(
                  expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 17,
                  color: BColor.dim,
                ),
              ],
            ),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.only(top: 1, bottom: 8, right: 8),
            child: Text(
              text,
              style: const TextStyle(fontSize: 13.2, height: 1.5, color: Color(0xFF8D99A2)),
            ),
          ),
      ],
    );
  }
}

IconData toolIcon(String name) {
  switch (name) {
    case 'shell_command':
      return Icons.terminal_rounded;
    case 'read_file_lines':
    case 'read_file_chars':
    case 'get_scratchpad_folder':
      return Icons.description_outlined;
    case 'edit_file_tool':
    case 'replace_file':
      return Icons.edit_outlined;
    case 'web_search':
    case 'web_extract':
      return Icons.language_rounded;
    case 'run_python':
      return Icons.code_rounded;
    case 'view_images':
      return Icons.image_outlined;
    case 'list_dir':
    case 'find_files':
    case 'create_folder':
      return Icons.folder_open_outlined;
    case 'search_file_line':
      return Icons.search_rounded;
    case 'delete':
      return Icons.delete_outline_rounded;
    case 'bionic_tool':
      return Icons.auto_awesome_outlined;
    case 'attach_file':
    case 'load_file_attachment':
      return Icons.attach_file_rounded;
    case 'move':
    case 'copy':
      return Icons.drive_file_move_outline;
    case 'request_readonly_access':
    case 'request_read_write_access':
      return Icons.folder_shared_outlined;
    default:
      return Icons.build_outlined;
  }
}

class ToolCallTile extends StatelessWidget {
  const ToolCallTile({
    super.key,
    required this.call,
    required this.client,
    required this.expanded,
    required this.onToggle,
  });

  final Map<String, dynamic> call;
  final ApiClient client;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = call;
    final name = _str(c['name']);
    final title = _str(c['title']).isNotEmpty ? _str(c['title']) : name;
    final params = _str(c['paramsText']);
    final result = c['result'] is Map ? _map(c['result']) : null;
    final isError = result != null && result['isError'] == true;
    final fc = result != null && result['fileChanged'] is Map ? _map(result['fileChanged']) : null;
    final hasDetails = result != null || params.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: hasDetails ? onToggle : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(toolIcon(name), size: 16, color: BColor.dim),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: BColor.dim,
                    ),
                  ),
                ),
                if (fc != null) FileChangeBadge(fileChanged: fc),
                if (isError)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Text('failed', style: TextStyle(fontSize: 11.5, color: BColor.red)),
                  ),
                const SizedBox(width: 4),
                Icon(
                  expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 16,
                  color: BColor.muted,
                ),
              ],
            ),
          ),
        ),
        if (expanded) _details(params: params, result: result, isError: isError, fc: fc),
      ],
    );
  }

  Widget _details({
    required String params,
    required Map<String, dynamic>? result,
    required bool isError,
    required Map<String, dynamic>? fc,
  }) {
    final children = <Widget>[];
    if (params.isNotEmpty) {
      children.add(Text(params, style: _monoStyle));
    }
    if (result == null) {
      children.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 8),
            Text('Waiting for result…', style: TextStyle(fontSize: 12, color: BColor.muted)),
          ],
        ),
      );
    } else {
      final rtext = _str(result['text']);
      final images = _maps(result['images']);
      if (params.isNotEmpty && (rtext.isNotEmpty || images.isNotEmpty)) {
        children.add(const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1)));
      }
      if (rtext.isNotEmpty) {
        const maxShow = 4000;
        final shown = rtext.length > maxShow ? '${rtext.substring(0, maxShow)}\n…' : rtext;
        children.add(
          Text(
            shown,
            style: _monoStyle.copyWith(color: isError ? const Color(0xFFFFA2A4) : const Color(0xFFD3DCE3)),
          ),
        );
        final total = result['textChars'];
        if (result['textTruncated'] == true && total is num) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Showing ${maxShow ~/ 1000}k of ${total.toInt() ~/ 1000}k characters',
                style: const TextStyle(fontSize: 11.5, color: BColor.muted),
              ),
            ),
          );
        }
      } else if (images.isEmpty && fc == null) {
        children.add(const Text('(no output)', style: TextStyle(fontSize: 12, color: BColor.muted)));
      }
      if (fc != null) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const Icon(Icons.edit_outlined, size: 14, color: BColor.dim),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _str(fc['path']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: BColor.dim),
                  ),
                ),
                FileChangeBadge(fileChanged: fc),
              ],
            ),
          ),
        );
      }
      for (final img in images) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: RemoteImage(url: _str(img['url']), client: client, maxHeight: 260),
          ),
        );
      }
    }
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 8),
      padding: const EdgeInsets.all(11),
      width: double.infinity,
      decoration: BoxDecoration(
        color: BColor.codeBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BColor.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

class FileChangeBadge extends StatelessWidget {
  const FileChangeBadge({super.key, required this.fileChanged});

  final Map<String, dynamic> fileChanged;

  @override
  Widget build(BuildContext context) {
    final added = (fileChanged['added'] is num) ? (fileChanged['added'] as num).toInt() : null;
    final removed = (fileChanged['removed'] is num) ? (fileChanged['removed'] as num).toInt() : null;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (added != null) Text('+$added', style: const TextStyle(fontSize: 11.5, color: BColor.green)),
          if (added != null && removed != null) const SizedBox(width: 4),
          if (removed != null) Text('−$removed', style: const TextStyle(fontSize: 11.5, color: BColor.red)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Elicitation (approval request) card
// ---------------------------------------------------------------------------

class ElicitationCard extends StatelessWidget {
  const ElicitationCard({super.key, required this.block});

  final Map<String, dynamic> block;

  @override
  Widget build(BuildContext context) {
    final title = _str(block['title']);
    final description = _str(block['description']);
    final steps = _maps(block['steps']);
    final answers = block['answers'] is List ? _maps(block['answers']) : null;
    final pending = answers == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: BColor.panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: pending ? BColor.amber.withValues(alpha: 0.55) : BColor.borderHi),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  pending ? Icons.hourglass_top_rounded : Icons.check_circle_outline_rounded,
                  size: 16,
                  color: pending ? BColor.amber : BColor.green,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title.isNotEmpty ? title : 'Approval request',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: BColor.text),
                  ),
                ),
              ],
            ),
            if (description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(description, style: const TextStyle(fontSize: 13, color: BColor.dim)),
              ),
            for (final st in steps)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _str(st['question']),
                  style: const TextStyle(fontSize: 13.5, height: 1.4, color: BColor.text),
                ),
              ),
            const SizedBox(height: 10),
            if (answers != null)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final a in answers)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: BColor.accentSoft,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: BColor.accent.withValues(alpha: 0.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_rounded, size: 14, color: BColor.accent),
                          const SizedBox(width: 5),
                          Text(
                            _str(a['label']).isNotEmpty ? _str(a['label']) : _str(a['value']),
                            style: const TextStyle(fontSize: 12.5, color: BColor.text),
                          ),
                        ],
                      ),
                    ),
                ],
              )
            else
              Row(
                children: [
                  const Icon(Icons.hourglass_bottom_rounded, size: 14, color: BColor.amber),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Waiting for an answer on the PC',
                      style: TextStyle(fontSize: 12.5, color: BColor.amber),
                    ),
                  ),
                ],
              ),
            if (answers == null && steps.any((s) => _maps(s['choices']).isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final st in steps)
                      for (final ch in _maps(st['choices']))
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: BColor.borderHi),
                          ),
                          child: Text(
                            _str(ch['label']),
                            style: const TextStyle(fontSize: 12, color: BColor.dim),
                          ),
                        ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Misc blocks
// ---------------------------------------------------------------------------

class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.block});

  final Map<String, dynamic> block;

  @override
  Widget build(BuildContext context) {
    final message = _str(block['message']);
    final code = _str(block['errorCode']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: BColor.redSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: BColor.red.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.error_outline_rounded, size: 17, color: BColor.red),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message, style: const TextStyle(fontSize: 13.5, height: 1.4, color: BColor.text)),
                  if (code.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(code, style: const TextStyle(fontSize: 11.5, color: BColor.muted)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DividerLabel extends StatelessWidget {
  const DividerLabel({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(label, style: const TextStyle(fontSize: 12, color: BColor.muted)),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class SlashCommandView extends StatelessWidget {
  const SlashCommandView({super.key, required this.block});

  final Map<String, dynamic> block;

  @override
  Widget build(BuildContext context) {
    final text = _str(block['text']);
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: BColor.panel, borderRadius: BorderRadius.circular(8)),
          child: Text(text, style: const TextStyle(fontSize: 12, color: BColor.dim)),
        ),
      ),
    );
  }
}

class SubSessionCard extends StatelessWidget {
  const SubSessionCard({super.key, required this.block, this.onOpenSession});

  final Map<String, dynamic> block;
  final void Function(String sessionId)? onOpenSession;

  @override
  Widget build(BuildContext context) {
    final sid = _str(block['sessionId']);
    final title = _str(block['title']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: sid.isNotEmpty && onOpenSession != null ? () => onOpenSession!(sid) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.account_tree_outlined, size: 17, color: BColor.dim),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Sub-session', style: TextStyle(fontSize: 11, color: BColor.muted)),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: BColor.text),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20, color: BColor.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small "Worked for 16s" line of a turn that had no tool calls or
/// reasoning at all (nothing to fold into a [WorkGroupView]).
class TurnSummaryLine extends StatelessWidget {
  const TurnSummaryLine({super.key, required this.durationMs});

  final int durationMs;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Text(
          'Worked for ${formatDuration(durationMs.toDouble())}',
          style: const TextStyle(fontSize: 11.5, color: BColor.muted),
        ),
      ),
    );
  }
}
