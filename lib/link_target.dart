/// Classifies a link tapped in a chat message.
///
/// Chat links come in three flavours:
///  * links to the internet (anything with a web/mail/other scheme) — the app
///    shows a warning and opens them in the browser;
///  * files the gateway itself serves (`/api/projects/:pid/files/:key`) —
///    images and other files the harness attached to the transcript;
///  * files on the PC: `file://` URIs, absolute paths, `~/...` or a path
///    relative to the working folder of the chat.
///
/// The last two open in the bottom file tab inside the session screen.
enum LinkTargetKind { ignore, external, gatewayFile, hostFile }

class LinkTarget {
  const LinkTarget({
    required this.kind,
    this.href = '',
    this.url = '',
    this.filePath,
    this.projectId,
    this.storeKey,
    this.baseDir,
  });

  final LinkTargetKind kind;

  /// The link destination exactly as the markdown wrote it.
  final String href;

  /// External URL to launch, or the base-relative gateway path of a file.
  final String url;

  /// Cleaned path of a PC file (percent-decoded, no `#fragment`, no `:line`
  /// suffix). Relative when the link was relative to the chat folder.
  final String? filePath;

  /// Gateway file identity (`/api/projects/:pid/files/:key`).
  final String? projectId;
  final String? storeKey;

  /// Folder a relative [filePath] resolves against (the chat working folder).
  final String? baseDir;

  bool get isFile => kind == LinkTargetKind.gatewayFile || kind == LinkTargetKind.hostFile;

  /// Gateway path of a file the gateway serves.
  String? get gatewayPath => kind != LinkTargetKind.gatewayFile
      ? null
      : '/api/projects/${Uri.encodeComponent(projectId ?? '')}/files/${Uri.encodeComponent(storeKey ?? '')}';

  /// Short name for the file tab: the last segment of the path.
  String get fileName {
    final p = (kind == LinkTargetKind.gatewayFile ? storeKey : filePath) ?? '';
    final i = p.lastIndexOf(RegExp(r'[\\/]'));
    final name = i >= 0 ? p.substring(i + 1) : p;
    return name.isEmpty ? p : name;
  }

  /// Full path shown under the title in the file tab.
  String get displayPath {
    if (kind == LinkTargetKind.gatewayFile) return gatewayPath ?? '';
    final p = filePath ?? '';
    final b = baseDir ?? '';
    if (b.isEmpty || p.isEmpty || !isRelativePath(p)) return p;
    final sep = b.contains('\\') && !b.contains('/') ? '\\' : '/';
    final rel = sep == '\\' ? p.replaceAll('/', '\\') : p;
    if (b.endsWith('/') || b.endsWith('\\')) return '$b$rel';
    return '$b$sep$rel';
  }
}

final RegExp _winDrive = RegExp(r'^[A-Za-z]:[\\/]');
final RegExp _schemeRe = RegExp(r'^([A-Za-z][A-Za-z0-9+.\-]*):');
final RegExp _lineSuffix = RegExp(r':\d+(?::\d+)?$');
final RegExp _gatewayPathRe = RegExp(r'^/api/projects/([^/]+)/files/([^/]+)$');

/// True when [path] is not anchored (no drive, no leading slash, no `~`).
bool isRelativePath(String path) {
  if (path.isEmpty) return false;
  if (path.startsWith('/') || path.startsWith('~')) return false;
  if (_winDrive.hasMatch(path)) return false;
  return true;
}

/// Classifies [href] without touching the network.
///
/// [gatewayBaseUrl] is the gateway the app is connected to (so files it serves
/// are recognised as files, not as external links); [workingDirectory] is the
/// working folder of the chat, used as the base for relative paths.
LinkTarget classifyLink(
  String? href, {
  required String gatewayBaseUrl,
  String? workingDirectory,
}) {
  final raw = (href ?? '').trim();
  if (raw.isEmpty || raw.startsWith('#')) {
    return const LinkTarget(kind: LinkTargetKind.ignore);
  }

  final base = _trimSlashes(gatewayBaseUrl.trim());
  final gw = _gatewayFile(raw, base);
  if (gw != null) return gw;

  final baseDir = (workingDirectory ?? '').trim();

  // `file://` links written by agents point at a file on the PC.
  if (raw.toLowerCase().startsWith('file:')) {
    final p = _pathFromFileUri(raw);
    if (p == null || p.isEmpty) return LinkTarget(kind: LinkTargetKind.ignore, href: raw);
    return LinkTarget(kind: LinkTargetKind.hostFile, href: raw, filePath: _cleanLocalPath(p));
  }

  // Windows drive paths (`C:\...`, `C:/...`) and UNC paths (`\\server\share`).
  // Checked before the scheme rule: `C:` parses as a URI scheme.
  if (_winDrive.hasMatch(raw) || raw.startsWith('\\\\')) {
    final p = _cleanLocalPath(raw);
    if (p.isEmpty) return LinkTarget(kind: LinkTargetKind.ignore, href: raw);
    return LinkTarget(kind: LinkTargetKind.hostFile, href: raw, filePath: p);
  }

  // Anything with a scheme (http, https, mailto, tel, ftp, ...) goes to the
  // browser / another app after the warning.
  if (_schemeRe.hasMatch(raw)) {
    return LinkTarget(kind: LinkTargetKind.external, href: raw, url: raw);
  }

  // No scheme: a path on the PC — POSIX absolute, `~/...`, or relative to the
  // working folder of the chat.
  final cleaned = _cleanLocalPath(raw);
  if (cleaned.isEmpty) return LinkTarget(kind: LinkTargetKind.ignore, href: raw);
  final relative = isRelativePath(cleaned);
  return LinkTarget(
    kind: LinkTargetKind.hostFile,
    href: raw,
    filePath: cleaned,
    baseDir: relative && baseDir.isNotEmpty ? baseDir : null,
  );
}

String _trimSlashes(String s) => s.endsWith('/') ? s.substring(0, s.length - 1) : s;

/// `/api/projects/<pid>/files/<key>` — relative to the gateway or on its origin.
LinkTarget? _gatewayFile(String raw, String base) {
  String? path;
  if (raw.startsWith('/api/projects/')) {
    path = raw;
  } else if (base.isNotEmpty && raw.startsWith('$base/')) {
    path = raw.substring(base.length);
  } else if (raw.startsWith('http://') || raw.startsWith('https://')) {
    final u = Uri.tryParse(raw);
    final b = Uri.tryParse(base);
    if (u == null || b == null || !u.hasAuthority || !b.hasAuthority) return null;
    if (u.scheme != b.scheme || u.host.toLowerCase() != b.host.toLowerCase() || u.port != b.port) return null;
    path = u.path;
  } else {
    return null;
  }
  final cut = path.indexOf(RegExp(r'[?#]'));
  if (cut >= 0) path = path.substring(0, cut);
  final m = _gatewayPathRe.firstMatch(path);
  if (m == null) return null;
  final pid = Uri.decodeComponent(m.group(1)!);
  final key = Uri.decodeComponent(m.group(2)!);
  if (pid.isEmpty || key.isEmpty) return null;
  return LinkTarget(
    kind: LinkTargetKind.gatewayFile,
    href: raw,
    url: raw,
    projectId: pid,
    storeKey: key,
  );
}

/// Turns a `file://` URI into a path the gateway can resolve: `file:///C:/x`
/// → `C:/x`, `file:///home/me/x` → `/home/me/x`, `file://host/share/x` →
/// UNC `\\host\share\x`.
String? _pathFromFileUri(String raw) {
  final u = Uri.tryParse(raw);
  if (u == null || u.scheme.toLowerCase() != 'file') return null;
  var p = u.path;
  try {
    p = Uri.decodeComponent(p);
  } catch (_) {
    // keep the raw path when it has broken percent escapes
  }
  final host = u.host;
  if (host.isNotEmpty && host.toLowerCase() != 'localhost') {
    final rest = p.replaceAll('/', '\\');
    return '\\\\$host$rest';
  }
  if (RegExp(r'^/[A-Za-z]:[/\\]').hasMatch(p)) {
    return p.substring(1);
  }
  return p;
}

/// Strips `#fragment`, `?query`, percent-escapes and a trailing `:line(:col)`.
String _cleanLocalPath(String raw) {
  var p = raw.trim();
  if (p.isEmpty) return p;
  final hash = p.indexOf('#');
  if (hash >= 0) p = p.substring(0, hash);
  final q = p.indexOf('?');
  if (q >= 0) p = p.substring(0, q);
  if (p.contains('%')) {
    try {
      p = Uri.decodeComponent(p);
    } catch (_) {
      // keep the raw path when it has broken percent escapes
    }
  }
  final m = _lineSuffix.firstMatch(p);
  if (m != null && m.start > 0) p = p.substring(0, m.start);
  return p.trim();
}
