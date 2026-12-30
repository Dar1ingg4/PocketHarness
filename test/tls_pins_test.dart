import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/tls_pins.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('sha256Hex matches the FIPS 180-4 vectors', () {
    expect(sha256Hex(const []), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(sha256Hex(utf8.encode('abc')), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    expect(
      sha256Hex(utf8.encode('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq')),
      '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
    );
  });

  test('formatFingerprint groups hex into colon-separated bytes', () {
    expect(formatFingerprint('a1b2c3d4'), 'A1:B2:C3:D4');
  });

  test('originOf returns the HTTPS origin only', () {
    expect(TlsTrust.originOf('https://100.122.34.95:8787/path'), 'https://100.122.34.95:8787');
    expect(TlsTrust.originOf('https://pc.example/'), 'https://pc.example:443');
    expect(TlsTrust.originOf('http://100.122.34.95:8787'), '');
    expect(TlsTrust.originOf('[::1]'), '');
  });

  test('trust() persists a pin and load() restores it', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    TlsTrust.instance.resetForTest();
    final fp = 'ab' * 32;
    await TlsTrust.instance.trust('https://10.0.0.1:8787', fp, prefs);
    expect(TlsTrust.instance.pinned('https://10.0.0.1:8787'), fp);
    TlsTrust.instance.resetForTest();
    expect(TlsTrust.instance.pinned('https://10.0.0.1:8787'), isNull);
    await TlsTrust.instance.load(prefs);
    expect(TlsTrust.instance.pinned('https://10.0.0.1:8787'), fp);
    TlsTrust.instance.resetForTest();
  });

  test('TOFU: self-signed HTTPS is rejected once, then accepted after the pin is trusted', () async {
    TlsTrust.instance.resetForTest();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final certPem = File('test/fixtures/tls_test_cert.pem').readAsStringSync();
    final keyPem = File('test/fixtures/tls_test_key.pem').readAsStringSync();
    final ctx = SecurityContext()
      ..useCertificateChainBytes(utf8.encode(certPem))
      ..usePrivateKeyBytes(utf8.encode(keyPem));
    final server = await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, ctx);
    addTearDown(() async => server.close(force: true));
    server.listen((req) {
      req.response
        ..statusCode = 200
        ..write('ok')
        ..close();
    });
    final origin = 'https://127.0.0.1:${server.port}';

    // 1. Unknown certificate: the handshake fails and the fingerprint is recorded.
    final first = createTrustedHttpClient();
    await expectLater(first.get(Uri.parse('$origin/')), throwsA(anything));
    first.close();
    final observed = TlsTrust.instance.observed(origin);
    expect(observed, isNotNull);
    expect(observed, hasLength(64));
    expect(TlsTrust.instance.pinned(origin), isNull);

    // 2. Trust the exact fingerprint: the very next handshake succeeds.
    await TlsTrust.instance.trust(origin, observed!, prefs);
    final second = createTrustedHttpClient();
    final res = await second.get(Uri.parse('$origin/'));
    second.close();
    expect(res.statusCode, 200);
    expect(res.body, 'ok');

    // 3. A different certificate for the same origin is rejected again.
    await TlsTrust.instance.trust(origin, '00' * 32, prefs);
    final third = createTrustedHttpClient();
    await expectLater(third.get(Uri.parse('$origin/')), throwsA(anything));
    third.close();
    TlsTrust.instance.resetForTest();
  });
}
