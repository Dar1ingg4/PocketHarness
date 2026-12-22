// Slash-command parsing for the composer ("/" opens the command list, like in
// Bionic on the PC). Kept pure so the logic can be unit-tested.
//
// Bionic only runs a command when its "/" menu option is picked: sending the
// text "/compact" as a message just goes to the model. The app therefore
// detects built-in commands and asks the gateway to run them through the
// harness menu (`POST /api/control/slash_command`).

import 'models.dart';

/// Text typed in the composer that starts with a slash command word.
class SlashInput {
  const SlashInput(this.key, this.args);

  /// The command word without "/", lowercased (e.g. "compact").
  final String key;

  /// Everything after the command word (e.g. "My chat" for "/rename My chat").
  final String args;
}

/// Parses "/compact" or "/rename My chat". Returns null for ordinary text
/// ("/usr/bin is broken", "hello /compact", "/" alone).
SlashInput? parseSlashInput(String text) {
  final m = RegExp(r'^/([a-zA-Z][a-zA-Z0-9-]*)(?:\s+([\s\S]*))?$').firstMatch(text.trim());
  if (m == null) return null;
  return SlashInput(m.group(1)!.toLowerCase(), (m.group(2) ?? '').trim());
}

String _slug(String s) => s
    .trim()
    .toLowerCase()
    .replaceFirst(RegExp(r'^/+'), '')
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

/// Matches a command by id, keyword ("/compact"), alias or label ("Compact").
SlashCommand? findSlashCommand(List<SlashCommand> commands, String value) {
  final raw = value.trim();
  if (raw.isEmpty) return null;
  final key = _slug(raw);
  final label = raw.replaceFirst(RegExp(r'^/+'), '').replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  for (final c in commands) {
    if (c.id == key || _slug(c.label) == key || c.label.toLowerCase() == label) return c;
    if (_slug(c.keyword) == key) return c;
    for (final a in c.aliases) {
      if (_slug(a) == key) return c;
    }
  }
  return null;
}

/// Suggestions for the "/" list: every whitespace-separated token of [query]
/// must appear in the command label, keyword or id. Prefix matches go first.
List<SlashCommand> filterSlashCommands(List<SlashCommand> commands, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return commands;
  final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  final scored = <MapEntry<SlashCommand, int>>[];
  for (final c in commands) {
    final hay = '${c.label} ${c.keyword} ${c.id}'.toLowerCase();
    if (!tokens.every(hay.contains)) continue;
    final label = c.label.toLowerCase();
    final first = tokens.first;
    final score = label.startsWith(first)
        ? 0
        : (label.contains(first) || _slug(c.keyword).startsWith(first))
            ? 1
            : 2;
    scored.add(MapEntry(c, score));
  }
  // List.sort is not stable on all platforms: keep the server order inside a tier.
  final indexed = scored.asMap().entries.toList()
    ..sort((a, b) {
      final byScore = a.value.value.compareTo(b.value.value);
      return byScore != 0 ? byScore : a.key.compareTo(b.key);
    });
  return [for (final e in indexed) e.value.key];
}

/// The command whose keyword (or alias) is typed exactly, e.g. "/compact"
/// or "/review". Null when the text has arguments or is not a keyword.
SlashCommand? exactSlashCommand(List<SlashCommand> commands, String text) {
  final t = text.trim();
  if (!t.startsWith('/') || t.contains(RegExp(r'\s'))) return null;
  final key = _slug(t);
  if (key.isEmpty) return null;
  for (final c in commands) {
    if (_slug(c.keyword) == key) return c;
    for (final a in c.aliases) {
      if (_slug(a) == key) return c;
    }
  }
  return null;
}

/// What pressing Send with a slash command should do.
enum SlashSendKind {
  /// Not a command: send the text as a normal message.
  message,

  /// Run [SlashSendPlan.command] with [SlashSendPlan.args] via the gateway.
  run,

  /// The command needs an argument (e.g. "/rename" without a name).
  needArgs,

  /// The text is a partial query that still matches commands ("/co").
  pick,
}

class SlashSendPlan {
  const SlashSendPlan(this.kind, {this.command, this.args = ''});
  const SlashSendPlan.message() : this(SlashSendKind.message);

  final SlashSendKind kind;
  final SlashCommand? command;
  final String args;
}

/// Decides how pressing Send treats [text] when the harness supports slash
/// commands.
SlashSendPlan planSlashSend(List<SlashCommand> commands, String text) {
  final input = parseSlashInput(text);
  if (input != null) {
    final cmd = findSlashCommand(commands, input.key);
    if (cmd != null) {
      if (cmd.takesArgs) {
        if (input.args.isEmpty) return SlashSendPlan(SlashSendKind.needArgs, command: cmd);
        return SlashSendPlan(SlashSendKind.run, command: cmd, args: input.args);
      }
      // "/compact something" is ordinary text, not the command.
      if (input.args.isNotEmpty) return const SlashSendPlan.message();
      return SlashSendPlan(SlashSendKind.run, command: cmd);
    }
  }
  final t = text.trim();
  if (t.startsWith('/') && !t.contains(RegExp(r'\s')) && commands.isNotEmpty) {
    if (filterSlashCommands(commands, t.substring(1)).isNotEmpty) {
      return const SlashSendPlan(SlashSendKind.pick);
    }
  }
  return const SlashSendPlan.message();
}
