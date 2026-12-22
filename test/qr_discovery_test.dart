import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/discovery.dart';
import 'package:pocket_harness/drafts.dart';
import 'package:pocket_harness/qr_payload.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('parsePairPayload', () {
    test('parses the full pairing URI printed by the PC', () {
      final p = parsePairPayload(
        'pocketharness://pair?v=1&host=192.168.1.3&port=8787&name=Home%20PC&code=abcd-efgh&tls=0',
      );
      expect(p, isNotNull);
      expect(p!.host, '192.168.1.3');
      expect(p.port, 8787);
      expect(p.name, 'Home PC');
      expect(p.code, 'ABCD-EFGH');
      expect(p.hasCode, isTrue);
      expect(p.tls, isFalse);
      expect(p.address, '192.168.1.3:8787');
      expect(p.baseUrl, 'http://192.168.1.3:8787');
    });

    test('TLS flag turns the address into https', () {
      final p = parsePairPayload('pocketharness://pair?v=1&host=100.122.34.95&port=9443&code=ABCD2345&tls=1');
      expect(p, isNotNull);
      expect(p!.tls, isTrue);
      expect(p.address, 'https://100.122.34.95:9443');
      expect(p.baseUrl, 'https://100.122.34.95:9443');
      expect(p.code, 'ABCD-2345');
    });

    test('accepts plain http(s) links and host:port', () {
      final http = parsePairPayload('http://10.0.0.5:9000/some/path');
      expect(http!.host, '10.0.0.5');
      expect(http.port, 9000);
      expect(http.hasCode, isFalse);

      final https = parsePairPayload('https://pc.example.tailnet.ts.net');
      expect(https!.host, 'pc.example.tailnet.ts.net');
      expect(https.port, 8787);
      expect(https.tls, isTrue);

      final plain = parsePairPayload('100.122.34.95:8787');
      expect(plain!.host, '100.122.34.95');
      expect(plain.port, 8787);

      final bare = parsePairPayload('my-pc');
      expect(bare!.host, 'my-pc');
      expect(bare.port, 8787);
    });

    test('rejects text that is not a pairing payload', () {
      expect(parsePairPayload(''), isNull);
      expect(parsePairPayload('hello world'), isNull);
      expect(parsePairPayload('pocketharness://pair?v=1'), isNull);
      expect(parsePairPayload('pocketharness://pair?host=1.2.3.4&port=99999'), isNull);
      expect(parsePairPayload('pocketharness://pair?host=1.2.3.4&port=abc'), isNull);
      expect(parsePairPayload('http://'), isNull);
    });

    test('formatPairCode groups 8 characters as XXXX-XXXX', () {
      expect(formatPairCode('abcd2345'), 'ABCD-2345');
      expect(formatPairCode('ab cd-2345'), 'ABCD-2345');
      expect(formatPairCode(''), '');
    });
  });

  group('discovery', () {
    test('broadcast targets include the limited broadcast and each /24', () {
      final t = discoveryBroadcastTargets(['192.168.1.3', '100.122.34.95', '127.0.0.1', '10.1.2.3', 'bad', '192.168.1.3']);
      expect(t, ['255.255.255.255', '192.168.1.255', '100.122.34.255', '10.1.2.255']);
    });

    test('parses a discovery answer and picks the address in the phone subnet', () {
      final raw = jsonEncode({
        'app': 'pocketharness',
        'discovery': 1,
        'v': 1,
        'name': 'HomePC',
        'port': 8787,
        'version': '2.0.0',
        'harness': 'bionic',
        'tls': false,
        'addresses': [
          {'kind': 'tailscale', 'address': '100.122.34.95'},
          {'kind': 'wifi', 'address': '192.168.1.3'},
        ],
      });
      final sameSubnet = parseDiscoveryReply(raw, senderAddress: '192.168.1.42');
      expect(sameSubnet, isNotNull);
      expect(sameSubnet!.address, '192.168.1.3');
      expect(sameSubnet.label, 'HomePC');
      expect(sameSubnet.port, 8787);
      expect(sameSubnet.detail, '192.168.1.3 · bionic · v2.0.0');
      expect(sameSubnet.appAddress, '192.168.1.3:8787');
      expect(sameSubnet.addresses.length, 2);

      final overTailscale = parseDiscoveryReply(raw, senderAddress: '100.122.34.95');
      expect(overTailscale!.address, '100.122.34.95');

      // Unknown sender network -> prefer Wi-Fi over the Tailscale CGNAT range.
      final unknown = parseDiscoveryReply(raw);
      expect(unknown!.address, '192.168.1.3');
    });

    test('falls back to the sender address when the answer lists no addresses', () {
      final raw = jsonEncode({'app': 'pocketharness', 'discovery': 1, 'port': 8787, 'name': 'Box'});
      final h = parseDiscoveryReply(raw, senderAddress: '10.0.0.9');
      expect(h, isNotNull);
      expect(h!.address, '10.0.0.9');
      expect(h.label, 'Box');
    });

    test('rejects foreign or malformed replies', () {
      expect(parseDiscoveryReply('not json', senderAddress: '10.0.0.1'), isNull);
      expect(parseDiscoveryReply(jsonEncode({'app': 'other', 'discovery': 1, 'port': 8787}), senderAddress: '10.0.0.1'), isNull);
      expect(parseDiscoveryReply(jsonEncode({'app': 'pocketharness', 'discovery': 0, 'port': 8787}), senderAddress: '10.0.0.1'), isNull);
      expect(parseDiscoveryReply(jsonEncode({'app': 'pocketharness', 'discovery': 1}), senderAddress: '10.0.0.1'), isNull);
      expect(parseDiscoveryReply(jsonEncode({'app': 'pocketharness', 'discovery': 1, 'port': 8787}), senderAddress: null), isNull);
    });

    test('UDP probe reaches a responder on localhost and returns its host', () async {
      final server = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0, reuseAddress: true);
      final seenProbes = <String>[];
      server.listen((event) {
        if (event != RawSocketEvent.read) return;
        while (true) {
          final dg = server.receive();
          if (dg == null) break;
          final text = utf8.decode(dg.data);
          seenProbes.add(text);
          server.send(
            utf8.encode(jsonEncode({
              'app': 'pocketharness',
              'discovery': 1,
              'v': 1,
              'name': 'Test PC',
              'port': 8787,
              'version': '2.0.0',
              'harness': 'bionic',
              'tls': false,
              'addresses': [
                {'kind': 'wifi', 'address': '192.168.77.5'},
              ],
            })),
            dg.address,
            dg.port,
          );
        }
      });
      addTearDown(server.close);

      final hosts = await discoverPocketHarnessHosts(
        timeout: const Duration(milliseconds: 700),
        port: server.port,
        targetsOverride: ['127.0.0.1'],
        localAddressesOverride: const [],
      );

      expect(seenProbes, isNotEmpty);
      expect(jsonDecode(seenProbes.first), {'app': 'pocketharness', 'discover': 1, 'v': 1});
      expect(hosts, hasLength(1));
      expect(hosts.single.label, 'Test PC');
      // The answer reached us from 127.0.0.1, which is not in 192.168.77.0/24,
      // so the reported Wi-Fi address is used.
      expect(hosts.single.address, '192.168.77.5');
      expect(hosts.single.appAddress, '192.168.77.5:8787');
    });
  });

  group('DraftStore', () {
    test('keeps drafts per host/project/session and clears empty ones', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      expect(DraftStore.load(prefs, '10.0.0.1:8787', 'p1', 's1'), '');
      await DraftStore.save(prefs, 'http://10.0.0.1:8787/', 'p1', 's1', 'half-written task');
      expect(DraftStore.load(prefs, '10.0.0.1:8787', 'p1', 's1'), 'half-written task');
      expect(DraftStore.load(prefs, '10.0.0.1:8787', 'p1', 's2'), '');
      expect(DraftStore.load(prefs, '10.0.0.1:8787', 'p2', 's1'), '');
      expect(DraftStore.load(prefs, '10.0.0.2:8787', 'p1', 's1'), '');

      await DraftStore.save(prefs, '10.0.0.1:8787', 'p1', 's1', '   ');
      expect(DraftStore.load(prefs, '10.0.0.1:8787', 'p1', 's1'), '');

      await DraftStore.save(prefs, '10.0.0.1:8787', 'p1', 's1', 'again');
      await DraftStore.clear(prefs, '10.0.0.1:8787', 'p1', 's1');
      expect(DraftStore.load(prefs, '10.0.0.1:8787', 'p1', 's1'), '');
    });
  });
}
