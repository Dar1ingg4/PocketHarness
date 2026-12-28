import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/desktop/desktop_api.dart';
import 'package:pocket_harness/desktop/desktop_models.dart';
import 'package:pocket_harness/desktop/desktop_platform.dart';
import 'package:pocket_harness/desktop/desktop_settings.dart';
import 'package:pocket_harness/desktop/harness_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('harness catalogue', () {
    test('ids are unique and cover every bridge adapter', () {
      final ids = kDesktopHarnesses.map((h) => h.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, containsAll(['bionic', 'claude', 'codex', 'deepseek', 'antigravity', 'gemini', 'qwen', 'opencode', 'openai', 'cli']));
    });

    test('debug launch specs', () {
      expect(desktopHarnessById('bionic')!.debugCommand, contains('--remote-debugging-port=9222'));
      expect(desktopHarnessById('claude')!.debugCommand, 'claude --debug');
      expect(desktopHarnessById('codex')!.debugEnv['RUST_LOG'], 'debug');
      expect(desktopHarnessById('gemini')!.debugCommand, 'gemini --debug');
      expect(desktopHarnessById('opencode')!.debugCommand, contains('--print-logs'));
      expect(desktopHarnessById('cli')!.canLaunchDebug, isFalse);
      for (final h in kDesktopHarnesses) {
        if (h.id != 'cli') expect(h.canLaunchDebug, isTrue, reason: h.id);
      }
    });
  });

  group('gateway arguments', () {
    test('bionic gets the default CDP port', () {
      expect(buildGatewayArgs(port: 8787, harness: 'bionic'), ['bridge.mjs', '--port', '8787', '--harness', 'bionic', '--cdp-port', '9222']);
    });

    test('an explicit --cdp-port is not duplicated and other harnesses do not get one', () {
      expect(
        buildGatewayArgs(port: 9000, harness: 'bionic', extraArgs: '--cdp-port 9333 --debugger'),
        ['bridge.mjs', '--port', '9000', '--harness', 'bionic', '--cdp-port', '9333', '--debugger'],
      );
      expect(buildGatewayArgs(port: 8787, harness: 'claude', cdpPort: 9223), ['bridge.mjs', '--port', '8787', '--harness', 'claude']);
    });

    test('splitArgs keeps quoted paths and drops extra spaces', () {
      expect(
        splitArgs('  --a  1  --claude-cwd "D:\\my work\\repo" --b \'x y\' '),
        ['--a', '1', '--claude-cwd', 'D:\\my work\\repo', '--b', 'x y'],
      );
      expect(splitArgs(''), isEmpty);
    });
  });

  group('repo discovery', () {
    late Directory tmp;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('ph_desktop_test_');
    });

    tearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    void makeBridge(Directory repo) {
      final b = Directory('${repo.path}/bridge')..createSync(recursive: true);
      File('${b.path}/bridge.mjs').writeAsStringSync('// stub');
    }

    test('configured folder wins when it has bridge/bridge.mjs', () {
      final repo = Directory('${tmp.path}/repo')..createSync();
      makeBridge(repo);
      expect(findRepoDir(configured: repo.path), repo.path);
      expect(findRepoDir(configured: tmp.path, executablePath: '${repo.path}/build/out.exe', currentDir: tmp.path), isNotNull);
    });

    test('walks up from the executable and from the current folder', () {
      final repo = Directory('${tmp.path}/repo')..createSync();
      makeBridge(repo);
      final exe = '${repo.path}/build/windows/x64/runner/Debug/pocket_harness.exe';
      expect(findRepoDir(configured: '', executablePath: exe, currentDir: tmp.path), repo.path);
      expect(findRepoDir(configured: '', executablePath: '${tmp.path}/nowhere/app.exe', currentDir: '${repo.path}/lib/desktop'), repo.path);
    });

    test('returns null when no folder looks like PocketHarness', () {
      final empty = Directory('${tmp.path}/empty')..createSync();
      expect(findRepoDir(configured: '', executablePath: '${empty.path}/app.exe', currentDir: empty.path), isNull);
    });

    test('bionic exe candidates prefer the explicit folder', () {
      final list = bionicExeCandidates(env: {'BIONIC_EXE_DEFAULT': r'X:\custom\Bionic.exe', 'LOCALAPPDATA': r'C:\L'});
      expect(list.first, r'X:\custom\Bionic.exe');
    });
  });

  group('desktop settings', () {
    test('defaults and persistence', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(DesktopSettings.port(prefs), 8787);
      expect(DesktopSettings.harness(prefs), 'bionic');
      expect(DesktopSettings.cdpPort(prefs), 9222);
      expect(DesktopSettings.extraArgs(prefs), '');
      await DesktopSettings.save(prefs, repoDir: 'D:/ph', port: 9000, harness: 'claude', extraArgs: '--x', cdpPort: 9223);
      expect(DesktopSettings.repoDir(prefs), 'D:/ph');
      expect(DesktopSettings.port(prefs), 9000);
      expect(DesktopSettings.harness(prefs), 'claude');
      expect(DesktopSettings.extraArgs(prefs), '--x');
      expect(DesktopSettings.cdpPort(prefs), 9223);
      await prefs.setInt(DesktopSettings.kPortKey, 70000);
      expect(DesktopSettings.port(prefs), 8787);
    });
  });

  group('models', () {
    test('overview parses pending requests, devices and scopes', () {
      final o = Overview.fromJson({
        'version': '2.4.0', 'hostname': 'PC', 'passwordSet': true, 'passwordUpdatedAt': 1700000000000,
        'scopes': [{'id': 'view', 'label': 'View projects, sessions and transcripts'}],
        'pending': [
          {'id': 'r1', 'deviceName': 'Phone', 'platform': 'android', 'ip': '100.1.2.3', 'status': 'pending', 'createdAt': 1, 'expiresAt': 2, 'want': 'host'},
          {'id': 'r2', 'deviceName': 'Old', 'status': 'denied', 'createdAt': 1, 'expiresAt': 2},
        ],
        'devices': [
          {'id': 'd1', 'name': 'Phone', 'platform': 'android', 'scopes': ['view', 'send'], 'remembered': true, 'lastSeenAt': 5},
          {'id': 'd2', 'name': 'Session', 'platform': 'ios', 'scopes': ['view'], 'remembered': false},
        ],
        'serverTime': 99,
      });
      expect(o.version, '2.4.0');
      expect(o.passwordSet, isTrue);
      expect(o.scopes.single.id, 'view');
      expect(o.pending.length, 2);
      expect(o.activePending.single.id, 'r1');
      expect(o.activePending.single.isHostRequest, isTrue);
      expect(o.devices.first.remembered, isTrue);
      expect(o.rememberedCount, 1);
      expect(o.devices.first.lastSeenAt, 5);
      expect(o.devices.last.lastSeenAt, isNull);
    });

    test('net status parses variants, conditions and the firewall fix', () {
      final n = NetStatus.fromJson({
        'mode': 'managed', 'port': 8787,
        'variants': [
          {'id': 'tailscale', 'label': 'Tailscale', 'state': 'ok', 'enabled': true, 'available': true, 'address': '100.1.2.3', 'hostPort': '100.1.2.3:8787', 'bound': true, 'conditions': [{'ok': true, 'text': 'Tailscale is connected'}]},
          {'id': 'wifi', 'label': 'Wi-Fi', 'state': 'unavailable', 'enabled': true, 'available': false, 'bound': false, 'conditions': [{'ok': false, 'text': 'Windows Firewall allows incoming TCP 8787', 'fix': 'firewall'}]},
        ],
      });
      expect(n.variant('tailscale')!.state, 'ok');
      expect(n.variant('tailscale')!.hasFirewallFix, isFalse);
      expect(n.variant('wifi')!.hasFirewallFix, isTrue);
      expect(n.isLegacy, isFalse);
    });

    test('pair payload, host status and audit events', () {
      final p = PairPayload.fromJson({
        'hostname': 'PC', 'port': 8787, 'tls': false, 'serverTime': 100,
        'code': {'code': 'ABCD-EFGH', 'expiresAt': 200, 'ttlMs': 300000},
        'addresses': [{'kind': 'wifi', 'label': 'Wi-Fi', 'address': '192.168.1.5', 'port': 8787, 'scheme': 'http', 'hostPort': '192.168.1.5:8787', 'appAddress': '192.168.1.5:8787', 'uri': 'pocketharness://pair?v=1'}],
      });
      expect(p.code!.code, 'ABCD-EFGH');
      expect(p.addresses.single.hostPort, '192.168.1.5:8787');
      final h = HostStatus.fromJson({'connected': true, 'device': {'name': 'Pixel', 'platform': 'android'}, 'capabilities': ['tap', 'shell'], 'pending': 1});
      expect(h.connected, isTrue);
      expect(h.deviceName, 'Pixel');
      expect(h.capabilities, ['tap', 'shell']);
      final e = AuditEvent.fromJson({'t': 123, 'type': 'request.approved', 'deviceId': 'd1', 'scopes': ['view', 'send']});
      expect(e.type, 'request.approved');
      expect(e.time, 123);
      expect(e.data['scopes'], ['view', 'send']);
    });
  });

  group('DesktopApi', () {
    test('sends the loopback admin header and parses the overview', () async {
      late http.Request seen;
      final client = MockClient((req) async {
        seen = req;
        return http.Response(jsonEncode({'ok': true, 'version': '2.4.0', 'hostname': 'PC', 'passwordSet': false, 'scopes': [], 'pending': [], 'devices': [], 'serverTime': 1}), 200);
      });
      final api = DesktopApi(port: 8787, client: client);
      final o = await api.overview();
      expect(seen.url.toString(), 'http://127.0.0.1:8787/api/admin/overview');
      expect(seen.headers['x-pocketharness-admin'], '1');
      expect(o.version, '2.4.0');
      api.close();
    });

    test('approve posts id, scopes and remember', () async {
      late Map<String, dynamic> body;
      final client = MockClient((req) async {
        body = (jsonDecode(req.body) as Map).cast<String, dynamic>();
        return http.Response(jsonEncode({'ok': true}), 200);
      });
      final api = DesktopApi(port: 8787, client: client);
      await api.approve('r1', ['view', 'send'], true);
      expect(body['id'], 'r1');
      expect(body['scopes'], ['view', 'send']);
      expect(body['remember'], isTrue);
      api.close();
    });

    test('gateway errors carry code and message', () async {
      final client = MockClient((req) async => http.Response(jsonEncode({'error': {'code': 'scopes_required', 'message': 'Pick at least one permission'}}), 400));
      final api = DesktopApi(port: 8787, client: client);
      await expectLater(
        api.approve('r1', [], true),
        throwsA(isA<DesktopApiException>()
            .having((e) => e.code, 'code', 'scopes_required')
            .having((e) => e.message, 'message', 'Pick at least one permission')),
      );
      api.close();
    });

    test('connection failures become unreachable errors', () async {
      final client = MockClient((req) async => throw const SocketException('refused'));
      final api = DesktopApi(port: 8787, client: client);
      await expectLater(api.health(), throwsA(isA<DesktopApiException>().having((e) => e.code, 'code', 'unreachable')));
      api.close();
    });

    test('audit returns the events list', () async {
      final client = MockClient((req) async => http.Response(jsonEncode({'ok': true, 'events': [{'t': 5, 'type': 'device.revoked', 'deviceId': 'd1'}]}), 200));
      final api = DesktopApi(port: 8787, client: client);
      final events = await api.audit(limit: 10);
      expect(events.single.type, 'device.revoked');
      expect(events.single.data['deviceId'], 'd1');
      api.close();
    });
  });
}
