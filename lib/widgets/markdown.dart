import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../theme.dart';
import 'code_block.dart';

MarkdownStyleSheet appMarkdownStyle(BuildContext context) {
  final base = TextStyle(fontSize: 15, height: 1.45, color: BColor.text);
  final mono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12.5,
    height: 1.4,
    color: CodeColor.base,
  );

  return MarkdownStyleSheet(
    p: base,
    pPadding: const EdgeInsets.only(bottom: 6),
    h1: base.copyWith(fontSize: 21, fontWeight: FontWeight.w700, height: 1.25),
    h1Padding: const EdgeInsets.only(top: 12, bottom: 4),
    h2: base.copyWith(fontSize: 18.5, fontWeight: FontWeight.w700, height: 1.25),
    h2Padding: const EdgeInsets.only(top: 10, bottom: 4),
    h3: base.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.3),
    h3Padding: const EdgeInsets.only(top: 8, bottom: 3),
    h4: base.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700),
    h4Padding: const EdgeInsets.only(top: 6, bottom: 2),
    h5: base.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
    h5Padding: const EdgeInsets.only(top: 6, bottom: 2),
    h6: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: BColor.dim),
    h6Padding: const EdgeInsets.only(top: 6, bottom: 2),
    em: base.copyWith(fontStyle: FontStyle.italic),
    strong: base.copyWith(fontWeight: FontWeight.w700),
    del: base.copyWith(decoration: TextDecoration.lineThrough, color: BColor.dim),
    a: TextStyle(
      color: BColor.link,
      decoration: TextDecoration.underline,
      decorationColor: BColor.link,
    ),
    code: mono.copyWith(backgroundColor: BColor.codeBg),
    codeblockPadding: const EdgeInsets.all(11),
    codeblockDecoration: BoxDecoration(
      color: BColor.codeBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: BColor.border),
    ),
    codeblockAlign: WrapAlignment.start,
    blockquote: base.copyWith(color: BColor.dim, fontSize: 14.5, height: 1.4),
    blockquotePadding: const EdgeInsets.only(left: 12, top: 3, bottom: 3),
    blockquoteDecoration: BoxDecoration(
      border: Border(left: BorderSide(color: BColor.borderHi, width: 3)),
    ),
    blockSpacing: 6,
    listIndent: 20,
    listBullet: base,
    listBulletPadding: const EdgeInsets.only(right: 6),
    tableHead: base.copyWith(fontWeight: FontWeight.w700, fontSize: 13.5),
    tableBody: base.copyWith(fontSize: 13.5),
    tableBorder: TableBorder.all(color: BColor.border, width: 1),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    tableHeadAlign: TextAlign.left,
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: BColor.border, width: 1)),
    ),
  );
}

class _CodeBlockBuilder extends MarkdownElementBuilder {

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final code = element.textContent;
    if (code.trim().isEmpty) return const SizedBox.shrink();
    var language = '';
    final children = element.children;
    if (children != null) {
      for (final c in children) {
        if (c is md.Element && c.tag == 'code') {
          final cls = c.attributes['class'] ?? '';
          if (cls.startsWith('language-')) {
            language = cls.substring('language-'.length);
          } else if (cls.isNotEmpty) {
            language = cls;
          }
          break;
        }
      }
    }
    return CodeBlock(code: code, language: language);
  }
}

/// Called when a link inside [AppMarkdown] is tapped, with the link text and
/// its destination exactly as the markdown wrote it.
typedef MarkdownLinkTap = void Function(String text, String? href);

class AppMarkdown extends StatelessWidget {
  const AppMarkdown(this.data, {super.key, this.onLongPress, this.onLinkTap});

  final String data;

  /// Kept for call-site compatibility; text is now selectable, so a long press
  /// selects a part of the message instead of copying all of it.
  final VoidCallback? onLongPress;

  /// Called when a link is tapped. Without it links are shown but inert.
  final MarkdownLinkTap? onLinkTap;

  @override
  Widget build(BuildContext context) {
    if (data.trim().isEmpty) return const SizedBox.shrink();
    return MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: appMarkdownStyle(context),
      builders: {'pre': _CodeBlockBuilder()},
      onTapLink: onLinkTap == null
          ? null
          : (text, href, title) {
              if (href != null && href.trim().isNotEmpty) onLinkTap!(text, href);
            },
    );
  }
}
