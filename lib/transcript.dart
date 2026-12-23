import 'dart:convert';

import 'l10n.dart';
import 'theme.dart';

/// Builds the display list of a session transcript from the raw bridge blocks.
///
/// Like desktop Bionic, everything the agent does between two plain-text
/// answers — reasoning, tool calls/results, sub-session cards — is folded into
/// one collapsible work-trace group:
///   * while the turn has no `turnSummary` yet the group is labelled with what
///     was called: "Called 3 tools, read 2 files, edited 1 file" (or "Worked");
///   * once the turn's `turnSummary` arrives the group reads "Worked for 16s".
/// Plain text answers stay visible; approvals, errors, interrupts and slash
/// commands are not folded.

String _str(dynamic v) => v == null ? '' : v.toString();

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

enum WorkEntryKind { reasoning, toolCall, toolResult, subSession }

class WorkEntry {
  const WorkEntry({
    required this.kind,
    required this.key,
    this.text = '',
    this.call = const <String, dynamic>{},
    this.block = const <String, dynamic>{},
  });

  final WorkEntryKind kind;

  /// Stable across transcript updates: the screen keys its expanded-state
  /// sets by this, so an opened "Reasoned" or tool details stay open when
  /// new blocks arrive.
  final String key;
  final String text;
  final Map<String, dynamic> call;
  final Map<String, dynamic> block;
}

class WorkCounts {
  const WorkCounts({this.tools = 0, this.readFiles = 0, this.editedFiles = 0});

  final int tools;
  final int readFiles;
  final int editedFiles;
}

String _pathFromParams(String paramsText) {
  if (paramsText.isEmpty) return '';
  try {
    final d = jsonDecode(paramsText);
    if (d is Map) {
      final p = d['path'] ?? d['file_path'];
      return p == null ? '' : p.toString();
    }
  } catch (_) {}
  return '';
}

WorkCounts _countWork(List<WorkEntry> entries) {
  final callIds = <String>{};
  final readPaths = <String>{};
  final editedPaths = <String>{};
  var anonymous = 0;
  for (final e in entries) {
    if (e.kind != WorkEntryKind.toolCall && e.kind != WorkEntryKind.toolResult) continue;
    final call = e.call;
    final id = _str(call['id']);
    String ref;
    if (id.isNotEmpty) {
      if (!callIds.add(id)) continue;
      ref = id;
    } else {
      anonymous++;
      ref = 'anon:$anonymous';
    }
    final result = call['result'] is Map ? _map(call['result']) : null;
    final fc = result != null && result['fileChanged'] is Map ? _map(result['fileChanged']) : null;
    if (fc != null) {
      final p = _str(fc['path']);
      editedPaths.add(p.isNotEmpty ? p : ref);
      continue;
    }
    final isError = result != null && result['isError'] == true;
    final name = _str(call['name']);
    if (!isError && (name == 'read_file_lines' || name == 'read_file_chars')) {
      final p = _pathFromParams(_str(call['paramsText']));
      readPaths.add(p.isNotEmpty ? p : ref);
    }
  }
  return WorkCounts(tools: callIds.length + anonymous, readFiles: readPaths.length, editedFiles: editedPaths.length);
}

/// "Called 3 tools, read 2 files, edited 1 file" — the Bionic wording.
String workCountsLabel(WorkCounts c) {
  if (c.tools == 0) return L10n.t('Worked');
  final parts = <String>[L10n.t('Called ${c.tools} ${c.tools == 1 ? 'tool' : 'tools'}')];
  if (c.readFiles > 0) parts.add(L10n.t('read ${c.readFiles} ${c.readFiles == 1 ? 'file' : 'files'}'));
  if (c.editedFiles > 0) parts.add(L10n.t('edited ${c.editedFiles} ${c.editedFiles == 1 ? 'file' : 'files'}'));
  return parts.join(', ');
}

sealed class TranscriptItem {
  const TranscriptItem();

  String get key;
}

class UserItem extends TranscriptItem {
  const UserItem(this.block);

  final Map<String, dynamic> block;

  @override
  String get key => 'b:${block['id']}';
}

class TextItem extends TranscriptItem {
  const TextItem({required this.key, required this.text});

  @override
  final String key;
  final String text;
}

class BlockItem extends TranscriptItem {
  const BlockItem(this.block);

  final Map<String, dynamic> block;

  @override
  String get key => 'b:${block['id']}';
}

class TurnSummaryItem extends TranscriptItem {
  const TurnSummaryItem({required this.key, required this.durationMs});

  @override
  final String key;
  final int durationMs;
}

class WorkGroupItem extends TranscriptItem {
  WorkGroupItem({required this.key, required this.entries, required this.counts});

  @override
  final String key;
  final List<WorkEntry> entries;
  final WorkCounts counts;

  /// Set from the turn's `turnSummary` block once the turn is finished.
  int? durationMs;
}

/// Label of a work-trace group header.
String workGroupLabel(WorkGroupItem g) {
  final ms = g.durationMs;
  if (ms != null) return L10n.t('Worked for ${formatDuration(ms.toDouble())}');
  return workCountsLabel(g.counts);
}

/// Plain text of one transcript item: answers, user text, tool titles and
/// results, reasoning — everything in-chat search should look through.
String transcriptItemText(TranscriptItem item) {
  final b = StringBuffer();
  switch (item) {
    case UserItem():
      b.write(_str(item.block['text']));
      for (final c in _maps(item.block['chips'])) {
        b.write(' ${_str(c['path'])} ${_str(c['name'])}');
      }
    case BlockItem():
      final blk = item.block;
      b.write(_str(blk['text']));
      b.write(' ${_str(blk['title'])} ${_str(blk['description'])} ${_str(blk['question'])}');
      b.write(' ${_str(blk['command'])} ${_str(blk['args'])} ${_str(blk['error'])}');
      for (final st in _maps(blk['steps'])) {
        b.write(' ${_str(st['title'])} ${_str(st['question'])} ${_str(st['text'])}');
      }
      for (final a in _maps(blk['answers'])) {
        b.write(' ${_str(a['answer'])} ${_str(a['text'])}');
      }
    case TextItem():
      b.write(item.text);
    case TurnSummaryItem():
      break;
    case WorkGroupItem():
      for (final e in item.entries) {
        b.write(' ${e.text}');
        if (e.call.isNotEmpty) {
          b.write(' ${_str(e.call['title'])} ${_str(e.call['name'])} ${_str(e.call['paramsText'])}');
          final res = e.call['result'] is Map ? _map(e.call['result']) : null;
          if (res != null) {
            b.write(' ${_str(res['text'])}');
            final fc = res['fileChanged'] is Map ? _map(res['fileChanged']) : null;
            if (fc != null) b.write(' ${_str(fc['path'])}');
          }
        }
        if (e.block.isNotEmpty) b.write(' ${_str(e.block['title'])}');
      }
  }
  return b.toString();
}

/// Folds a page of bridge blocks into the transcript items to render.
List<TranscriptItem> buildTranscriptItems(List<Map<String, dynamic>> blocks) {
  final items = <TranscriptItem>[];
  var entries = <WorkEntry>[];
  var turnGroups = <WorkGroupItem>[];
  var turnSummarySeen = 0;

  void flushGroup() {
    if (entries.isEmpty) return;
    final g = WorkGroupItem(
      key: 'w:${entries.first.key}',
      entries: entries,
      counts: _countWork(entries),
    );
    entries = <WorkEntry>[];
    turnGroups.add(g);
    items.add(g);
  }

  void closeTurn(int? durationMs) {
    flushGroup();
    if (durationMs != null) {
      for (final g in turnGroups) {
        g.durationMs = durationMs;
      }
      if (turnGroups.isEmpty) {
        turnSummarySeen++;
        items.add(TurnSummaryItem(key: 'ts:$turnSummarySeen', durationMs: durationMs));
      }
    }
    turnGroups = <WorkGroupItem>[];
  }

  for (final b in blocks) {
    final id = _str(b['id']);
    final kind = _str(b['kind']);
    switch (kind) {
      case 'user':
        closeTurn(null);
        items.add(UserItem(b));
        break;
      case 'assistant':
        final segs = _maps(b['segments']);
        for (var i = 0; i < segs.length; i++) {
          final s = segs[i];
          final type = _str(s['type']);
          if (type == 'reasoning') {
            final text = _str(s['text']);
            if (text.trim().isNotEmpty) {
              entries.add(WorkEntry(kind: WorkEntryKind.reasoning, key: 'r:$id:$i', text: text));
            }
          } else if (type == 'toolCall') {
            entries.add(WorkEntry(kind: WorkEntryKind.toolCall, key: 'c:$id:$i', call: _map(s['call'])));
          } else if (type == 'text') {
            final text = _str(s['text']);
            flushGroup();
            if (text.trim().isNotEmpty) {
              items.add(TextItem(key: 'x:$id:$i', text: text));
            }
          }
        }
        break;
      case 'toolResult':
        entries.add(WorkEntry(kind: WorkEntryKind.toolResult, key: 't:$id', call: _map(b['call'])));
        break;
      case 'subSessionRef':
        entries.add(WorkEntry(kind: WorkEntryKind.subSession, key: 's:$id', block: b));
        break;
      case 'turnSummary':
        final ms = b['durationMs'];
        closeTurn(ms is num ? ms.toInt() : null);
        break;
      case 'elicitation':
      case 'error':
      case 'interrupted':
      case 'slashCommand':
        flushGroup();
        items.add(BlockItem(b));
        break;
      default:
        break;
    }
  }
  closeTurn(null);
  return items;
}
