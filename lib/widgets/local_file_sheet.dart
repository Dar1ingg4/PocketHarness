import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../link_target.dart';
import '../local_file.dart';
import '../theme.dart';
import 'code_block.dart';
import 'l10n_text.dart';

/// How the file tab was left: minimized to the thin strip under the composer,
/// or closed for good.
enum FileTabResult { minimize, close }

/// Opens the bottom file tab for a link that points at a local file.
///
/// Swiping the sheet down or tapping outside counts as minimizing: the caller
/// shows the strip and the file can be reopened from it.
Future<FileTabResult?> showFileTabSheet(
  BuildContext context, {
  required ApiClient client,
  required LinkTarget target,
}) {
  return showModalBottomSheet<FileTabResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FileTabSheet(client: client, target: target),
  );
}

class FileTabSheet extends StatefulWidget {
  const FileTabSheet({super.key, required this.client, required this.target});

  final ApiClient client;
  final LinkTarget target;

  @override
  State<FileTabSheet> createState() => _FileTabSheetState();
}

class _FileTabSheetState extends State<FileTabSheet> {
  late Future<FilePreview> _future;

  @override
  void initState() {
    super.initState();
    _future = loadFilePreview(widget.client, widget.target);
  }

  void _retry() {
    setState(() => _future = loadFilePreview(widget.client, widget.target));
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.82;
    final path = widget.target.displayPath;
    return SafeArea(
      top: false,
      child: Container(
        key: const ValueKey('file-tab-sheet'),
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          color: BColor.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(top: BorderSide(color: BColor.borderHi)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: BColor.borderHi, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 2, 2),
              child: Row(
                children: [
                  Icon(fileIcon(widget.target.fileName, ''), size: 19, color: BColor.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.target.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: BColor.text),
                        ),
                        if (path.isNotEmpty)
                          Text(
                            path,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: BColor.muted),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('file-tab-minimize'),
                    tooltip: tr(context, 'Minimize'),
                    icon: Icon(Icons.keyboard_arrow_down_rounded, size: 25, color: BColor.dim),
                    onPressed: () => Navigator.of(context).pop(FileTabResult.minimize),
                  ),
                  IconButton(
                    key: const ValueKey('file-tab-close'),
                    tooltip: tr(context, 'Close'),
                    icon: Icon(Icons.close_rounded, size: 21, color: BColor.dim),
                    onPressed: () => Navigator.of(context).pop(FileTabResult.close),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: BColor.border),
            Flexible(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    return FutureBuilder<FilePreview>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return SizedBox(
            key: const ValueKey('file-tab-loading'),
            height: 150,
            child: Center(
              child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2)),
            ),
          );
        }
        if (snap.hasError) {
          return _FileErrorView(message: filePreviewError(snap.error!), path: widget.target.displayPath, onRetry: _retry);
        }
        final p = snap.data!;
        switch (p.kind) {
          case 'text':
            return _TextPreview(preview: p);
          case 'image':
            return _ImagePreview(preview: p);
          default:
            return _BinaryPreview(preview: p);
        }
      },
    );
  }
}

/// Language label for [highlightCode] from a file name's extension.
String fileLanguage(String name) {
  final dot = name.lastIndexOf('.');
  if (dot <= 0 || dot == name.length - 1) return '';
  final ext = name.substring(dot + 1).toLowerCase();
  switch (ext) {
    case 'dart':
    case 'py':
    case 'js':
    case 'mjs':
    case 'ts':
    case 'tsx':
    case 'jsx':
    case 'java':
    case 'kt':
    case 'kts':
    case 'swift':
    case 'c':
    case 'h':
    case 'cpp':
    case 'cc':
    case 'hpp':
    case 'cs':
    case 'go':
    case 'rs':
    case 'rb':
    case 'php':
    case 'lua':
    case 'sh':
    case 'bash':
    case 'zsh':
    case 'ps1':
    case 'sql':
    case 'json':
    case 'yml':
    case 'yaml':
    case 'toml':
    case 'ini':
    case 'xml':
    case 'html':
    case 'htm':
    case 'css':
    case 'scss':
      return ext == 'htm' ? 'html' : (ext == 'cc' || ext == 'hpp' ? 'cpp' : ext);
    default:
      return '';
  }
}

/// Small icon matching the file type.
IconData fileIcon(String name, String mime) {
  if (mime.startsWith('image/')) return Icons.image_outlined;
  final dot = name.lastIndexOf('.');
  final ext = dot > 0 ? name.substring(dot + 1).toLowerCase() : '';
  switch (ext) {
    case 'png':
    case 'jpg':
    case 'jpeg':
    case 'gif':
    case 'webp':
    case 'bmp':
    case 'svg':
      return Icons.image_outlined;
    case 'md':
    case 'markdown':
    case 'txt':
    case 'log':
      return Icons.article_outlined;
    case 'json':
    case 'yaml':
    case 'yml':
    case 'toml':
    case 'xml':
    case 'ini':
      return Icons.data_object_rounded;
    case 'pdf':
      return Icons.picture_as_pdf_outlined;
    case 'zip':
    case 'gz':
    case '7z':
    case 'rar':
    case 'tar':
      return Icons.folder_zip_outlined;
  }
  return Icons.description_outlined;
}

class _TextPreview extends StatelessWidget {
  const _TextPreview({required this.preview});

  final FilePreview preview;

  @override
  Widget build(BuildContext context) {
    final text = preview.text;
    if (text.isEmpty) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text('This file is empty', style: TextStyle(fontSize: 13, color: BColor.muted)),
        ),
      );
    }
    final lang = fileLanguage(preview.name);
    final wrap = lang.isEmpty;
    final rich = SelectableText.rich(
      highlightCode(text, lang),
      key: const ValueKey('file-tab-text'),
    );
    final Widget content = wrap
        ? rich
        : SingleChildScrollView(scrollDirection: Axis.horizontal, child: rich);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (preview.truncated)
          Container(
            key: const ValueKey('file-tab-truncated'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            color: BColor.codeBg,
            child: Text(
              'Showing the first ${formatBytes(kMaxFilePreviewBytes)} of ${formatBytes(preview.size)}',
              style: TextStyle(fontSize: 11.5, color: BColor.muted),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            child: content,
          ),
        ),
      ],
    );
  }
}

class _ImagePreview extends StatelessWidget {
  const _ImagePreview({required this.preview});

  final FilePreview preview;

  @override
  Widget build(BuildContext context) {
    final bytes = preview.bytes;
    if (bytes == null || bytes.isEmpty) return _BinaryPreview(preview: preview);
    return Container(
      color: BColor.codeBg,
      constraints: const BoxConstraints(minHeight: 180),
      padding: const EdgeInsets.all(10),
      child: Center(
        child: InteractiveViewer(
          key: const ValueKey('file-tab-image'),
          minScale: 1,
          maxScale: 5,
          child: Image.memory(bytes, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

class _BinaryPreview extends StatelessWidget {
  const _BinaryPreview({required this.preview});

  final FilePreview preview;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('file-tab-binary'),
      height: 180,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(fileIcon(preview.name, preview.mime), size: 30, color: BColor.muted),
              const SizedBox(height: 10),
              Text(
                'No preview for this file type',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: BColor.dim),
              ),
              const SizedBox(height: 4),
              Text(
                '${preview.name} · ${formatBytes(preview.size)}${preview.mime.isNotEmpty ? ' · ${preview.mime}' : ''}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, color: BColor.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileErrorView extends StatelessWidget {
  const _FileErrorView({required this.message, required this.path, required this.onRetry});

  final String message;
  final String path;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('file-tab-error'),
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 28, color: BColor.amber),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: BColor.text),
          ),
          if (path.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              path,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: BColor.muted),
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const ValueKey('file-tab-retry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// The minimized file tab: a thin strip under the composer that brings the
/// file tab back when tapped; the little × closes it for good.
class LocalFileStrip extends StatelessWidget {
  const LocalFileStrip({
    super.key,
    required this.target,
    required this.onExpand,
    required this.onClose,
  });

  final LinkTarget target;
  final VoidCallback onExpand;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BColor.panel,
      child: Container(
        key: const ValueKey('file-strip'),
        height: 32,
        decoration: BoxDecoration(border: Border(top: BorderSide(color: BColor.border))),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onExpand,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(fileIcon(target.fileName, ''), size: 14, color: BColor.dim),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          target.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: BColor.dim),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.keyboard_arrow_up_rounded, size: 16, color: BColor.muted),
                    ],
                  ),
                ),
              ),
            ),
            Tooltip(
              message: tr(context, 'Close'),
              child: InkWell(
                key: const ValueKey('file-strip-close'),
                onTap: onClose,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(Icons.close_rounded, size: 15, color: BColor.muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
