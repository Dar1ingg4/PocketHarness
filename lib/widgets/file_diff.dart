import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import 'l10n_text.dart';

/// One rendered diff line: unchanged context, a removed or an added line.
enum DiffOp { context, remove, add }

class DiffLine {
  const DiffLine(this.op, this.text, {this.oldNo, this.newNo});

  final DiffOp op;
  final String text;
  final int? oldNo;
  final int? newNo;
}

/// Line diff between two snippets (LCS for small inputs, plain remove+add for
/// huge ones). Pure function so it is unit-testable.
List<DiffLine> diffLines(String from, String to, {int? fromLine, int? toLine}) {
  final a = from.isEmpty ? <String>[] : from.split('\n');
  final b = to.isEmpty ? <String>[] : to.split('\n');
  final out = <DiffLine>[];
  final baseOld = fromLine == null ? null : fromLine + 1;
  final baseNew = toLine == null ? null : toLine + 1;

  if (a.length * b.length > 40000) {
    for (var i = 0; i < a.length; i++) {
      out.add(DiffLine(DiffOp.remove, a[i], oldNo: baseOld == null ? null : baseOld + i));
    }
    for (var j = 0; j < b.length; j++) {
      out.add(DiffLine(DiffOp.add, b[j], newNo: baseNew == null ? null : baseNew + j));
    }
    return out;
  }

  final n = a.length;
  final m = b.length;
  // dp[i][j] = LCS length of a[i:] and b[j:]
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = a[i] == b[j] ? dp[i + 1][j + 1] + 1 : (dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
    }
  }
  var i = 0;
  var j = 0;
  while (i < n && j < m) {
    if (a[i] == b[j]) {
      out.add(DiffLine(
        DiffOp.context,
        a[i],
        oldNo: baseOld == null ? null : baseOld + i,
        newNo: baseNew == null ? null : baseNew + j,
      ));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      out.add(DiffLine(DiffOp.remove, a[i], oldNo: baseOld == null ? null : baseOld + i));
      i++;
    } else {
      out.add(DiffLine(DiffOp.add, b[j], newNo: baseNew == null ? null : baseNew + j));
      j++;
    }
  }
  while (i < n) {
    out.add(DiffLine(DiffOp.remove, a[i], oldNo: baseOld == null ? null : baseOld + i));
    i++;
  }
  while (j < m) {
    out.add(DiffLine(DiffOp.add, b[j], newNo: baseNew == null ? null : baseNew + j));
    j++;
  }
  return out;
}

/// Collapsible ± diff of a file changed by a tool call.
///
/// Reads the bounded `fileChanged` object the bridge sends:
/// `{path, added, removed, changes: [{from, to, fromLine, toLine}], changesTruncated}`.
class FileDiffView extends StatefulWidget {
  const FileDiffView({super.key, required this.fileChanged, this.initiallyExpanded = false});

  final Map<String, dynamic> fileChanged;
  final bool initiallyExpanded;

  @override
  State<FileDiffView> createState() => _FileDiffViewState();
}

class _FileDiffViewState extends State<FileDiffView> {
  late bool _open = widget.initiallyExpanded;

  int get _added => widget.fileChanged['added'] is num ? (widget.fileChanged['added'] as num).toInt() : 0;
  int get _removed => widget.fileChanged['removed'] is num ? (widget.fileChanged['removed'] as num).toInt() : 0;

  List<Map<String, dynamic>> get _changes {
    final raw = widget.fileChanged['changes'];
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final path = '${widget.fileChanged['path'] ?? ''}'.trim();
    final hasChanges = _changes.isNotEmpty;
    final truncated = widget.fileChanged['changesTruncated'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          key: const ValueKey('diff-toggle'),
          borderRadius: BorderRadius.circular(8),
          onTap: hasChanges ? () => setState(() => _open = !_open) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 14, color: BColor.dim),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    path.isEmpty ? 'Changed file' : path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: BColor.dim),
                  ),
                ),
                if (_added > 0) Text('+$_added', style: TextStyle(fontSize: 11.5, color: BColor.green)),
                if (_added > 0 && _removed > 0) const SizedBox(width: 4),
                if (_removed > 0) Text('−$_removed', style: TextStyle(fontSize: 11.5, color: BColor.red)),
                if (hasChanges) ...[
                  const SizedBox(width: 4),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: BColor.muted),
                ],
              ],
            ),
          ),
        ),
        if (_open && hasChanges)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: BColor.bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: BColor.border),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final c in _changes) ..._changeLines(c),
                  if (truncated)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: Text(
                        'More changes are shown on the PC',
                        style: TextStyle(fontSize: 11.5, color: BColor.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _changeLines(Map<String, dynamic> c) {
    if (c['lineDiff'] is List) {
      // Pre-computed lines (tests / future bridge versions).
      final out = <Widget>[];
      for (final raw in c['lineDiff'] as List) {
        if (raw is! Map) continue;
        final op = switch ('${raw['op'] ?? ''}') {
          'add' => DiffOp.add,
          'remove' => DiffOp.remove,
          _ => DiffOp.context,
        };
        out.add(_DiffRow(op: op, text: '${raw['text'] ?? ''}', oldNo: raw['oldNo'] as int?, newNo: raw['newNo'] as int?));
      }
      return out;
    }
    final from = '${c['from'] ?? ''}';
    final to = '${c['to'] ?? ''}';
    final fromLine = c['fromLine'] is num ? (c['fromLine'] as num).toInt() : null;
    final toLine = c['toLine'] is num ? (c['toLine'] as num).toInt() : null;
    final lines = diffLines(from, to, fromLine: fromLine, toLine: toLine);
    // Collapse long runs of unchanged context to keep big edits readable.
    const context = 3;
    final keep = List<bool>.filled(lines.length, false);
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].op != DiffOp.context) {
        for (var k = i - context; k <= i + context; k++) {
          if (k >= 0 && k < lines.length) keep[k] = true;
        }
      }
    }
    final out = <Widget>[];
    var skipped = 0;
    for (var i = 0; i < lines.length; i++) {
      if (!keep[i]) {
        skipped++;
        continue;
      }
      if (skipped > 0) {
        out.add(Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
          child: Text('··· $skipped unchanged lines', style: TextStyle(fontSize: 11, color: BColor.muted)),
        ));
        skipped = 0;
      }
      final l = lines[i];
      out.add(_DiffRow(op: l.op, text: l.text, oldNo: l.oldNo, newNo: l.newNo));
    }
    if (skipped > 0) {
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
        child: Text('··· $skipped unchanged lines', style: TextStyle(fontSize: 11, color: BColor.muted)),
      ));
    }
    return out;
  }
}

class _DiffRow extends StatelessWidget {
  const _DiffRow({required this.op, required this.text, this.oldNo, this.newNo});

  final DiffOp op;
  final String text;
  final int? oldNo;
  final int? newNo;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final String sign;
    switch (op) {
      case DiffOp.add:
        bg = BColor.green.withValues(alpha: 0.16);
        fg = const Color(0xFF9FE4AC);
        sign = '+';
      case DiffOp.remove:
        bg = BColor.red.withValues(alpha: 0.16);
        fg = const Color(0xFFFFA2A4);
        sign = '−';
      case DiffOp.context:
        bg = Colors.transparent;
        fg = BColor.dim;
        sign = ' ';
    }
    final no = op == DiffOp.add ? newNo : oldNo;
    return Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Text(
              no == null ? '' : '$no',
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.35, color: BColor.muted),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$sign $text',
            style: TextStyle(fontFamily: 'monospace', fontSize: 11.8, height: 1.35, color: fg),
          ),
        ],
      ),
    );
  }
}
