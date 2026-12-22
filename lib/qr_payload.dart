import 'api.dart' show kDefaultBridgePort;

/// Everything encoded in a pairing QR code shown on the PC (`/pair` page):
/// the gateway address, an optional one-time pairing code and the TLS flag.
///
/// The PC encodes this URI:
///   pocketharness://pair?v=1&host=192.168.1.3&port=8787&name=HomePC&code=ABCD-EFGH&tls=0
///
/// The scanner also accepts a plain `http(s)://host:port` link or
/// `host:port` typed into a QR code by hand.
class PairPayload {
  const PairPayload({
    required this.host,
    required this.port,
    this.name = '',
    this.code = '',
    this.tls = false,
  });

  final String host;
  final int port;
  final String name;

  /// One-time pairing code (`XXXX-XXXX`), or '' when the QR had none.
  final String code;
  final bool tls;

  bool get hasCode => code.isNotEmpty;

  /// What goes into the address field: `host:port`, or `https://host:port`
  /// when the gateway uses TLS (so the scheme is not lost).
  String get address {
    final h = host.contains(':') && !host.startsWith('[') ? '[$host]' : host;
    final s = '$h:$port';
    return tls ? 'https://$s' : s;
  }

  String get baseUrl => tls ? address : 'http://$address';
}

/// Formats 8 characters as `XXXX-XXXX` (same alphabet rules as the gateway:
/// uppercase, no separators). Shorter/invalid input is returned uppercased.
String formatPairCode(String raw) {
  final s = raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (s.length != 8) return s;
  return '${s.substring(0, 4)}-${s.substring(4)}';
}

/// Parses scanned QR text into a [PairPayload], or returns null when the text
/// is not a PocketHarness pairing payload.
PairPayload? parsePairPayload(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;

  if (s.toLowerCase().startsWith('pocketharness://')) {
    Uri? u;
    try {
      u = Uri.tryParse(s);
    } catch (_) {
      u = null;
    }
    if (u == null) return null;
    final q = u.queryParameters;
    final host = (q['host'] ?? '').trim();
    if (host.isEmpty) return null;
    final port = _parsePort(q['port']);
    if (port == null) return null;
    return PairPayload(
      host: host,
      port: port,
      name: (q['name'] ?? '').trim(),
      code: formatPairCode(q['code'] ?? ''),
      tls: q['tls'] == '1' || q['tls'] == 'true',
    );
  }

  final lower = s.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    Uri? u;
    try {
      u = Uri.tryParse(s);
    } catch (_) {
      u = null;
    }
    if (u == null || u.host.isEmpty) return null;
    return PairPayload(
      host: u.host,
      port: u.hasPort ? u.port : kDefaultBridgePort,
      tls: u.scheme == 'https',
    );
  }

  // Plain `host:port` / `host` (IPv6 in brackets supported).
  if (s.contains(' ') || s.contains('\n')) return null;
  var host = s;
  var port = kDefaultBridgePort;
  if (s.startsWith('[')) {
    final end = s.indexOf(']');
    if (end < 0) return null;
    host = s.substring(1, end);
    final rest = s.substring(end + 1);
    if (rest.startsWith(':')) {
      final p = _parsePort(rest.substring(1));
      if (p == null) return null;
      port = p;
    } else if (rest.isNotEmpty) {
      return null;
    }
  } else {
    final colon = s.lastIndexOf(':');
    if (colon > 0 && colon == s.indexOf(':')) {
      final p = _parsePort(s.substring(colon + 1));
      if (p == null) return null;
      host = s.substring(0, colon);
      port = p;
    }
  }
  if (host.trim().isEmpty) return null;
  return PairPayload(host: host.trim(), port: port);
}

int? _parsePort(String? raw) {
  final s = (raw ?? '').trim();
  if (s.isEmpty) return kDefaultBridgePort;
  final p = int.tryParse(s);
  if (p == null || p < 1 || p > 65535) return null;
  return p;
}
