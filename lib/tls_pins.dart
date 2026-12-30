import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<int> _kSha256 = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

/// SHA-256 (FIPS 180-4) as lowercase hex. Implemented here so certificate
/// fingerprints need no extra package.
String sha256Hex(List<int> input) {
  final bitLength = input.length * 8;
  final paddedLength = ((input.length + 9 + 63) ~/ 64) * 64;
  final msg = Uint8List(paddedLength);
  msg.setRange(0, input.length, input);
  msg[input.length] = 0x80;
  final bd = ByteData.sublistView(msg);
  bd.setUint32(paddedLength - 8, (bitLength ~/ 0x100000000) & 0xffffffff);
  bd.setUint32(paddedLength - 4, bitLength & 0xffffffff);

  var h0 = 0x6a09e667;
  var h1 = 0xbb67ae85;
  var h2 = 0x3c6ef372;
  var h3 = 0xa54ff53a;
  var h4 = 0x510e527f;
  var h5 = 0x9b05688c;
  var h6 = 0x1f83d9ab;
  var h7 = 0x5be0cd19;
  final w = Uint32List(64);
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

  for (var off = 0; off < paddedLength; off += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = bd.getUint32(off + i * 4);
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h0;
    var b = h1;
    var c = h2;
    var d = h3;
    var e = h4;
    var f = h5;
    var g = h6;
    var h = h7;
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (h + s1 + ch + _kSha256[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }

  final out = ByteData(32);
  out.setUint32(0, h0);
  out.setUint32(4, h1);
  out.setUint32(8, h2);
  out.setUint32(12, h3);
  out.setUint32(16, h4);
  out.setUint32(20, h5);
  out.setUint32(24, h6);
  out.setUint32(28, h7);
  final bytes = out.buffer.asUint8List();
  final sb = StringBuffer();
  for (final b in bytes) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

/// Groups a hex fingerprint into `AB:CD:...` for humans to compare.
String formatFingerprint(String hex) {
  final up = hex.toUpperCase().replaceAll(RegExp(r'[^0-9A-F]'), '');
  final parts = <String>[];
  for (var i = 0; i + 1 < up.length; i += 2) {
    parts.add(up.substring(i, i + 2));
  }
  return parts.join(':');
}

/// Trust-on-first-use (TOFU) for HTTPS gateways with self-signed certificates.
///
/// The first time a PC answers over HTTPS with an unknown certificate the
/// handshake fails and the fingerprint is remembered as "observed"; the
/// connect screen then asks the user to compare it with the fingerprint shown
/// on the PC and trust it. Trusted fingerprints are stored per origin
/// (`https://host:port`); if the certificate ever changes, the phone asks
/// again instead of silently accepting a new one.
class TlsTrust {
  TlsTrust._();

  static final TlsTrust instance = TlsTrust._();
  static const _kPins = 'tls_pins_v1';

  final Map<String, String> _pins = {};
  final Map<String, String> _observed = {};
  bool _loaded = false;

  /// `https://host:port` for HTTPS URLs; '' for plain HTTP or bad input.
  static String originOf(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null || u.scheme != 'https' || u.host.isEmpty) return '';
    final host = u.host.contains(':') ? '[${u.host}]' : u.host;
    return 'https://$host:${u.hasPort ? u.port : 443}';
  }

  String? pinned(String origin) => _pins[origin];
  String? observed(String origin) => _observed[origin];

  Future<void> load(SharedPreferences prefs) async {
    if (_loaded) return;
    _loaded = true;
    final raw = prefs.getString(_kPins);
    if (raw == null || raw.isEmpty) return;
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        j.forEach((k, v) {
          final fp = v is Map ? v['sha256']?.toString() : v?.toString();
          if (fp != null && fp.isNotEmpty) _pins['$k'] = fp;
        });
      }
    } catch (_) {}
  }

  Future<void> trust(String origin, String fingerprint, SharedPreferences prefs) async {
    if (origin.isEmpty || fingerprint.isEmpty) return;
    _pins[origin] = fingerprint;
    final out = <String, dynamic>{};
    _pins.forEach((k, v) => out[k] = {'sha256': v, 'pinnedAt': DateTime.now().toIso8601String()});
    await prefs.setString(_kPins, jsonEncode(out));
  }

  Future<void> forget(String origin, SharedPreferences prefs) async {
    _pins.remove(origin);
    await prefs.setString(_kPins, jsonEncode({for (final e in _pins.entries) e.key: {'sha256': e.value}}));
  }

  /// Called from `HttpClient.badCertificateCallback`: remembers the offered
  /// certificate and accepts it only when its fingerprint is pinned.
  bool accept(String origin, X509Certificate cert) {
    final fp = sha256Hex(cert.der);
    _observed[origin] = fp;
    return _pins[origin] == fp;
  }

  /// Test hook: forget every pin and observed fingerprint in memory.
  void resetForTest() {
    _pins.clear();
    _observed.clear();
    _loaded = false;
  }
}

/// An HTTP client whose TLS handshakes accept self-signed gateway
/// certificates only when their fingerprint is pinned (see [TlsTrust]).
http.Client createTrustedHttpClient() {
  final io = HttpClient();
  io.badCertificateCallback = (cert, host, port) {
    final h = host.contains(':') && !host.startsWith('[') ? '[$host]' : host;
    return TlsTrust.instance.accept('https://$h:$port', cert);
  };
  return IOClient(io);
}
