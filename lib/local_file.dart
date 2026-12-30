import 'dart:convert';
import 'dart:typed_data';

import 'api.dart';
import 'control_text.dart';
import 'link_target.dart';

/// Text preview cap, the same as the gateway's `/api/host-files/read`.
const int kMaxFilePreviewBytes = 128 * 1024;

/// What the file tab shows for one local link.
class FilePreview {
  const FilePreview({
    required this.kind,
    required this.name,
    required this.path,
    required this.size,
    required this.mime,
    this.text = '',
    this.truncated = false,
    this.bytes,
  });

  /// `text`, `image` or `binary`.
  final String kind;
  final String name;
  final String path;
  final int size;
  final String mime;
  final String text;
  final bool truncated;

  /// Image bytes (only for [kind] `image`).
  final Uint8List? bytes;
}

/// Loads the preview for a local link: files on the PC go through
/// `/api/host-files/read` (plus `/api/host-files/raw` for images), files the
/// gateway serves through `/api/projects/:pid/files/:key`.
Future<FilePreview> loadFilePreview(ApiClient client, LinkTarget target) async {
  if (target.kind == LinkTargetKind.gatewayFile) return _loadGatewayFile(client, target);
  return _loadHostFile(client, target);
}

Future<FilePreview> _loadHostFile(ApiClient client, LinkTarget target) async {
  final path = target.filePath ?? '';
  final p = await client.readHostFile(path, base: target.baseDir);
  if (p.kind == 'image') {
    final bytes = await client.hostFileBytes(path, base: target.baseDir);
    return FilePreview(
      kind: bytes.isEmpty ? 'binary' : 'image',
      name: p.name.isNotEmpty ? p.name : target.fileName,
      path: p.path.isNotEmpty ? p.path : target.displayPath,
      size: p.size,
      mime: p.mime,
      bytes: bytes,
    );
  }
  return FilePreview(
    kind: p.kind,
    name: p.name.isNotEmpty ? p.name : target.fileName,
    path: p.path.isNotEmpty ? p.path : target.displayPath,
    size: p.size,
    mime: p.mime,
    text: p.text,
    truncated: p.truncated,
  );
}

Future<FilePreview> _loadGatewayFile(ApiClient client, LinkTarget target) async {
  final path = target.gatewayPath ?? '';
  final res = await client.gatewayFile(path);
  final bytes = res.bytes;
  final mime = res.mime;
  final name = target.fileName;
  if (_isRasterImage(mime)) {
    return FilePreview(
      kind: bytes.isEmpty ? 'binary' : 'image',
      name: name,
      path: path,
      size: bytes.length,
      mime: mime,
      bytes: bytes,
    );
  }
  final cut = bytes.length > kMaxFilePreviewBytes;
  final slice = cut ? Uint8List.sublistView(bytes, 0, kMaxFilePreviewBytes) : bytes;
  final text = _decodeText(slice, allowMalformed: cut);
  if (text != null) {
    return FilePreview(
      kind: 'text',
      name: name,
      path: path,
      size: bytes.length,
      mime: mime,
      text: text,
      truncated: cut,
    );
  }
  return FilePreview(kind: 'binary', name: name, path: path, size: bytes.length, mime: mime);
}

bool _isRasterImage(String mime) {
  switch (mime) {
    case 'image/png':
    case 'image/jpeg':
    case 'image/jpg':
    case 'image/gif':
    case 'image/webp':
    case 'image/bmp':
      return true;
  }
  return false;
}

/// Decodes bytes that look like text; returns null for binary content.
/// Mirrors the gateway's heuristic: NUL bytes and too many control characters
/// mean binary, the rest is decoded as UTF-8.
String? _decodeText(Uint8List bytes, {bool allowMalformed = false}) {
  final n = bytes.length < 8192 ? bytes.length : 8192;
  var control = 0;
  for (var i = 0; i < n; i++) {
    final b = bytes[i];
    if (b == 0) return null;
    if (b < 9 || (b > 13 && b < 32)) control++;
  }
  if (n > 0 && control / n > 0.08) return null;
  try {
    return utf8.decode(bytes, allowMalformed: allowMalformed);
  } on FormatException {
    return null;
  }
}

/// English source text (the l10n layer translates it) for a file preview
/// failure, keyed by the gateway error code.
String filePreviewError(Object error) {
  if (error is ApiException) {
    switch (error.code) {
      case 'insufficient_scope':
        return 'This device cannot read files on the PC — the Host files permission is off';
      case 'not_found':
        return 'File preview needs a newer PocketHarness gateway on the PC';
      case 'client_closed':
        return 'Disconnected — remote control was stopped on the PC.';
      case 'host_file_not_found':
      case 'host_path_not_found':
        return 'File not found on the PC';
      case 'bad_path':
      case 'path_required':
        return 'This link does not point to a valid file';
      case 'host_file_not_a_file':
        return 'That path on the PC is a folder, not a file.';
      case 'host_file_too_large':
        return 'The file on the PC is larger than 25 MB.';
      case 'host_file_unreadable':
      case 'host_path_denied':
        return 'The PC could not read that file.';
      case 'outside_roots':
        return 'That path is outside the folders shared from the PC.';
      case 'host_roots_unavailable':
        return 'No host folders are shared on the PC.';
    }
    final mapped = controlErrorText(error.code);
    if (mapped.isNotEmpty && mapped != error.code) return mapped;
    if (error.message.isNotEmpty) return error.message;
  }
  return 'Could not read the file';
}
