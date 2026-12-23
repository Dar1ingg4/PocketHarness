import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

const Set<String> _commonKeywords = {
  'if', 'else', 'for', 'while', 'do', 'switch', 'case', 'break', 'continue', 'return', 'throw', 'try',
  'catch', 'finally', 'class', 'extends', 'implements', 'with', 'new', 'const', 'final', 'var', 'late',
  'static', 'abstract', 'interface', 'enum', 'typedef', 'import', 'export', 'from', 'as', 'is', 'in', 'not',
  'and', 'or', 'async', 'await', 'yield', 'function', 'def', 'lambda', 'pass', 'raise', 'except', 'global',
  'nonlocal', 'None', 'True', 'False', 'self', 'this', 'super', 'public', 'private', 'protected', 'void',
  'int', 'double', 'float', 'bool', 'boolean', 'String', 'string', 'char', 'long', 'short', 'byte', 'struct',
  'type', 'package', 'func', 'go', 'defer', 'chan', 'select', 'range', 'map', 'fn', 'let', 'mut', 'impl',
  'trait', 'pub', 'use', 'mod', 'match', 'where', 'null', 'nil', 'true', 'false', 'undefined', 'typeof',
  'instanceof', 'delete', 'readonly', 'namespace', 'using', 'record', 'sealed', 'when', 'val', 'object',
  'companion', 'suspend', 'override', 'open', 'data', 'internal', 'operator', 'inline', 'noinline', 'by',
  'SELECT', 'FROM', 'WHERE', 'INSERT', 'INTO', 'UPDATE', 'DELETE', 'JOIN', 'LEFT', 'RIGHT', 'ON', 'ORDER',
  'BY', 'GROUP', 'LIMIT', 'CREATE', 'TABLE', 'ALTER', 'DROP', 'INDEX', 'AND', 'OR', 'NOT', 'NULL', 'AS',
  'IN', 'IS', 'LIKE', 'SET', 'VALUES', 'PRIMARY', 'KEY', 'FOREIGN', 'REFERENCES', 'DEFAULT', 'UNION',
  'echo', 'then', 'fi', 'done', 'esac', 'elif', 'local', 'source', 'set', 'cd', 'exit',
};

const Set<String> _hashCommentLangs = {'py', 'python', 'sh', 'bash', 'zsh', 'shell', 'yaml', 'yml', 'rb', 'ruby', 'toml', 'conf', 'ini', 'dockerfile', 'makefile', 'ps1', 'powershell'};
const Set<String> _dashCommentLangs = {'sql', 'lua', 'haskell'};
const Set<String> _dashCommentOnlyLangs = {'sql'};

/// Very small syntax highlighter used for markdown code blocks.
///
/// It is language-light on purpose (no external packages): comments, strings,
/// numbers, keywords, capitalised types and brackets are coloured; everything
/// else is kept as plain monospace text. The source text is never altered.
TextSpan highlightCode(String source, String? language, {TextStyle? baseStyle}) {
  final lang = (language ?? '').toLowerCase().trim();
  final base = baseStyle ?? const TextStyle(fontFamily: 'monospace', fontSize: 12.3, height: 1.45, color: CodeColor.base);
  final hashComments = _hashCommentLangs.any(lang.startsWith);
  final dashComments = _dashCommentLangs.contains(lang);
  final spans = <TextSpan>[];
  final buf = StringBuffer();
  var bufStyle = base;

  void flush() {
    if (buf.isEmpty) return;
    spans.add(TextSpan(text: buf.toString(), style: bufStyle));
    buf.clear();
  }

  void add(String text, TextStyle style) {
    if (buf.isNotEmpty && style != bufStyle) flush();
    bufStyle = style;
    buf.write(text);
  }

  final wordRe = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*');
  final numRe = RegExp(r'^(0x[0-9a-fA-F]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)');
  var i = 0;
  while (i < source.length) {
    final c = source[i];
    // block comments /* ... */
    if (c == '/' && i + 1 < source.length && source[i + 1] == '*') {
      final end = source.indexOf('*/', i + 2);
      final stop = end < 0 ? source.length : end + 2;
      add(source.substring(i, stop), base.copyWith(color: CodeColor.comment, fontStyle: FontStyle.italic));
      i = stop;
      continue;
    }
    // line comments // or #
    if (c == '/' && i + 1 < source.length && source[i + 1] == '/' && !_dashCommentOnlyLangs.contains(lang)) {
      var stop = source.indexOf('\n', i);
      if (stop < 0) stop = source.length;
      add(source.substring(i, stop), base.copyWith(color: CodeColor.comment, fontStyle: FontStyle.italic));
      i = stop;
      continue;
    }
    if (c == '#' && (hashComments || lang.isEmpty) && !(lang == 'dart' && source.startsWith('#!', i))) {
      var stop = source.indexOf('\n', i);
      if (stop < 0) stop = source.length;
      add(source.substring(i, stop), base.copyWith(color: CodeColor.comment, fontStyle: FontStyle.italic));
      i = stop;
      continue;
    }
    if (dashComments && c == '-' && i + 1 < source.length && source[i + 1] == '-') {
      var stop = source.indexOf('\n', i);
      if (stop < 0) stop = source.length;
      add(source.substring(i, stop), base.copyWith(color: CodeColor.comment, fontStyle: FontStyle.italic));
      i = stop;
      continue;
    }
    // strings (single, double, triple, backtick)
    if (c == '"' || c == "'" || c == '`') {
      final triple = source.startsWith(c * 3, i);
      final quote = triple ? c * 3 : c;
      var j = i + quote.length;
      while (j < source.length) {
        if (source[j] == '\\' && j + 1 < source.length) {
          j += 2;
          continue;
        }
        if (source.startsWith(quote, j)) {
          j += quote.length;
          break;
        }
        if (!triple && source[j] == '\n') break;
        j++;
      }
      add(source.substring(i, j), base.copyWith(color: CodeColor.string));
      i = j;
      continue;
    }
    // numbers
    if (RegExp(r'[0-9]').hasMatch(c)) {
      final m = numRe.firstMatch(source.substring(i));
      if (m != null) {
        add(m.group(0)!, base.copyWith(color: CodeColor.number));
        i += m.group(0)!.length;
        continue;
      }
    }
    // words
    if (RegExp(r'[A-Za-z_$]').hasMatch(c)) {
      final m = wordRe.matchAsPrefix(source, i);
      if (m != null) {
        final w = m.group(0)!;
        final prev = i > 0 ? source[i - 1] : '';
        final isProperty = prev == '.';
        TextStyle st = base;
        if (!isProperty && _commonKeywords.contains(w)) {
          st = base.copyWith(color: CodeColor.keyword, fontWeight: FontWeight.w600);
        } else if (!isProperty && RegExp(r'^[A-Z][A-Za-z0-9_]*$').hasMatch(w) && w.length > 1) {
          st = base.copyWith(color: CodeColor.type);
        } else {
          // function call: identifier followed by (
          var k = i + w.length;
          while (k < source.length && source[k] == ' ') {
            k++;
          }
          if (k < source.length && source[k] == '(' && !isProperty) {
            st = base.copyWith(color: CodeColor.type);
          }
        }
        add(w, st);
        i += w.length;
        continue;
      }
    }
    // brackets / punctuation
    if ('{}[]()'.contains(c)) {
      add(c, base.copyWith(color: CodeColor.punct));
      i++;
      continue;
    }
    add(c, base);
    i++;
  }
  flush();
  return TextSpan(style: base, children: spans);
}

/// A markdown fenced code block with a language label and a Copy button.
class CodeBlock extends StatelessWidget {
  const CodeBlock({super.key, required this.code, this.language});

  final String code;
  final String? language;

  @override
  Widget build(BuildContext context) {
    final lang = (language ?? '').trim();
    final clean = code.endsWith('\n') ? code.substring(0, code.length - 1) : code;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: BColor.codeBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(11, 2, 2, 2),
            decoration: BoxDecoration(
              color: BColor.panel,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
              border: Border(bottom: BorderSide(color: BColor.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    lang.isEmpty ? 'code' : lang,
                    style: TextStyle(fontSize: 11, height: 1.6, color: BColor.muted, fontFamily: 'monospace'),
                  ),
                ),
                InkWell(
                  key: const ValueKey('code-copy'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: clean));
                    final m = ScaffoldMessenger.maybeOf(context);
                    m?.hideCurrentSnackBar();
                    m?.showSnackBar(const SnackBar(content: Text('Copied'), duration: Duration(milliseconds: 900)));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded, size: 14, color: BColor.dim),
                        const SizedBox(width: 4),
                        Text('Copy', style: TextStyle(fontSize: 11.5, color: BColor.dim)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(11),
            child: SelectableText.rich(
              highlightCode(clean, lang),
              key: const ValueKey('code-block'),
            ),
          ),
        ],
      ),
    );
  }
}
