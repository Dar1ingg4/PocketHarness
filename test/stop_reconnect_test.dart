import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/app_settings.dart';
import 'package:pocket_harness/device_identity.dart';
import 'package:pocket_harness/events.dart';
import 'package:pocket_harness/main.dart';
import 'package:pocket_harness/reconnect_flow.dart';
import 'package:pocket_harness/screens/home_screen.dart';
import 'package:pocket_harness/screens/session_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/menu_drawer.dart';
import 'package:pocket_harness/widgets/settings_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';
const _kDeviceKey = 'phd_device_key';

/// A fake SSE transport: the test writes raw `event:` / `data:` frames into
/// [controller], like the bridge does when a device is stopped / revoked.
class _FakeSse extends http.BaseClient {
  final StreamController<List<int>> controller = StreamController<List<int>>();
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls++;
    return http.StreamedResponse(controller.stream, 200, headers: {'content-type': 'text/event-stream'});
  }

  void add(String text) {
    if (!controller.isClosed) controller.add(utf8.encode(text));
  }

  @override
  void close() {
    if (!controller.isClosed) controller.close();
    super.close();
  }
}

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Minimal in-memory PocketHarness gateway for the reconnect flow.
class _FakeBridge {
  bool authed = true;
  int loginCalls = 0;
  final List<String> requests = [];

  http.Client client() => MockClient((req) async {
        final path = req.url.path;
        requests.add('${req.method} $path');

        if (path == '/api/auth/login') {
          loginCalls++;
          Map<String, dynamic> body = {};
          try {
            body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          } catch (_) {}
          if (authed && body['token'] == _kDeviceKey) {
            return _json({
              'ok': true,
              'status': 'approved',
              'token': _kDeviceKey,
              'scopes': ['view', 'send', 'models', 'userFiles', 'hostFiles'],
              'deviceId': 'dev_1',
              'remembered': true,
            });
          }
          return _json({'ok': true, 'status': 'password_required'});
        }

        if (!authed) {
          return _json({
            'error': {'code': 'unauthorized', 'message': 'Missing or invalid bearer token'},
          }, 401);
        }

        switch (path) {
          case '/api/health':
            return _json({
              'ok': true,
              'hostname': 'TestPC',
              'version': '1.9.2',
              'projects': 1,
              'harness': {
                'id': 'bionic',
                'name': 'Bionic',
                'capabilities': [
                  'send',
                  'interrupt',
                  'models',
                  'approvals',
                  'newChat',
                  'open',
                  'queue',
                  'slashCommands',
                  'attachments',
                  'shellMode',
                  'files',
                ],
              },
            });
          case '/api/auth/me':
            return _json({
              'ok': true,
              'deviceId': 'dev_1',
              'name': 'Phone',
              'scopes': ['view', 'send', 'models', 'userFiles', 'hostFiles'],
              'isMaster': false,
              'remembered': true,
            });
          case '/api/control/status':
            return _json({
              'ok': true,
              'available': true,
              'connected': true,
              'ui': {
                'active': false,
                'composer': {
                  'sessionId': '',
                  'primaryLabel': 'Send',
                  'editorText': '',
                  'model': '',
                  'reasoning': '',
                },
                'pending': null,
                'tabs': <String>[],
              },
            });
          case '/api/projects':
            return _json({
              'projects': [
                {
                  'id': 'p1',
                  'name': 'No Project',
                  'projectType': 'regular',
                  'sessionCount': 1,
                  'subSessionCount': 0,
                  'totalSessions': 1,
                },
              ],
            });
          case '/api/projects/p1/sessions':
            return _json({
              'project': {'id': 'p1', 'name': 'No Project'},
              'counts': {'main': 1, 'transient': 0},
              'sessions': [
                {'id': 's1', 'title': 'Проверка связи', 'updatedAt': 1700000000000},
              ],
            });
          case '/api/projects/p1/sessions/s1/blocks':
            return _json({
              'unchanged': false,
              'session': {'id': 's1', 'title': 'Проверка связи', 'status': 'idle', 'updatedAt': 1700000000000},
              'headEntryId': 'e1',
              'totalEntries': 1,
              'blocks': [
                {
                  'id': 'e1',
                  'kind': 'assistant',
                  'segments': [
                    {'type': 'text', 'text': 'Hello from the transcript'},
                  ],
                },
              ],
              'nextOlder': null,
            });
          case '/api/projects/p1/sessions/s1/queue':
            return _json({'ok': true, 'supported': true, 'items': []});
          case '/api/events/focus':
            return _json({'ok': true});
        }
        return _json({
          'error': {'code': 'not_found', 'message': 'nope'},
        }, 404);
      });
}

Future<void> _settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump();
  }
}

Map<String, Object> _prefs({bool autoReconnect = false, bool held = false}) => {
      'app_role_v1': 'user',
      'bridge_url': _kBase,
      'bridge_token': _kDeviceKey,
      'bridge_hostname': 'TestPC',
      'update_checked_at': DateTime.now().millisecondsSinceEpoch,
      AppSettings.kAutoReconnectAfterStopKey: autoReconnect,
      'stopped_on_pc:$_kBase': held,
    };

void main() {
  group('AppSettings / StopHoldStore', () {
    test('auto-reconnect after Stop is off by default and can be toggled', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(AppSettings.autoReconnectAfterStop(prefs), isFalse);

      await AppSettings.setAutoReconnectAfterStop(prefs, true);
      expect(AppSettings.autoReconnectAfterStop(prefs), isTrue);

      await AppSettings.setAutoReconnectAfterStop(prefs, false);
      expect(AppSettings.autoReconnectAfterStop(prefs), isFalse);
    });

    test('stop hold is remembered per host (address normalised)', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(StopHoldStore.isHeld(prefs, '10.0.2.2:8787'), isFalse);

      await StopHoldStore.mark(prefs, '10.0.2.2:8787');
      expect(StopHoldStore.isHeld(prefs, _kBase), isTrue);
      expect(StopHoldStore.isHeld(prefs, 'http://10.0.2.2:8787/'), isTrue);
      expect(StopHoldStore.isHeld(prefs, '100.122.34.95:8787'), isFalse);

      await StopHoldStore.clear(prefs, 'http://10.0.2.2:8787');
      expect(StopHoldStore.isHeld(prefs, '10.0.2.2:8787'), isFalse);
    });
  });

  group('GatewayEvents.restart', () {
    test('after device.revoked the stream reopens and re-sends the focus on restart', () async {
      final focusCalls = <Map<String, dynamic>>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/api/events/focus') {
          focusCalls.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":{"code":"not_found","message":"nope"}}', 404);
      });
      final api = ApiClient(baseUrl: _kBase, token: 't', httpClient: mock);
      final fakes = <_FakeSse>[];
      final events = GatewayEvents(api, sseClientFactory: () {
        final f = _FakeSse();
        fakes.add(f);
        return f;
      });
      events.start();
      await _settlePlain();
      await events.focus('p1', 's1');
      fakes[0].add('event: hello\ndata: {"protocol":1,"streamId":"s_one"}\n\n');
      await _settlePlain();
      expect(focusCalls.last['streamId'], 's_one');

      fakes[0].add('event: device.revoked\ndata: {"reason":"revoked"}\n\n');
      await _settlePlain();
      expect(events.state.value, EventsState.revoked);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fakes, hasLength(1), reason: 'no automatic reconnect while revoked');

      events.restart();
      await _settlePlain();
      expect(fakes, hasLength(2));
      expect(events.state.value, EventsState.live);
      fakes[1].add('event: hello\ndata: {"protocol":1,"streamId":"s_two"}\n\n');
      await _settlePlain();
      expect(focusCalls.last, {'streamId': 's_two', 'projectId': 'p1', 'sessionId': 's1'});

      events.dispose();
      fakes[1].close();
    });
  });

  group('reloginWithSavedDevice', () {
    test('keeps the hold while the PC refuses the device', () async {
      SharedPreferences.setMockInitialValues(_prefs(held: true));
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(prefs, _kBase, deviceId: 'dev_1', token: _kDeviceKey);
      final bridge = _FakeBridge()..authed = false;

      final result = await reloginWithSavedDevice(prefs, baseUrl: _kBase, httpClient: bridge.client());
      expect(result.approved, isFalse);
      expect(result.error, 'password_required');
      expect(bridge.loginCalls, 1);
      expect(StopHoldStore.isHeld(prefs, _kBase), isTrue);
      // Only public endpoints were touched — no authenticated calls.
      expect(bridge.requests, ['GET /api/auth/info', 'POST /api/auth/login']);
    });

    test('coalesces simultaneous attempts for the same host into one login call', () async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(prefs, _kBase, deviceId: 'dev_1', token: _kDeviceKey);
      final bridge = _FakeBridge();
      final results = await Future.wait([
        reloginWithSavedDevice(prefs, baseUrl: _kBase, httpClient: bridge.client()),
        reloginWithSavedDevice(prefs, baseUrl: _kBase, httpClient: bridge.client()),
      ]);
      expect(results.every((r) => r.approved), isTrue);
      expect(bridge.loginCalls, 1);
    });

    test('approved sign-in updates the client, saves the connection and clears the hold', () async {
      SharedPreferences.setMockInitialValues(_prefs(held: true));
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(prefs, _kBase, deviceId: 'dev_1', token: _kDeviceKey);
      final bridge = _FakeBridge();
      final client = ApiClient(
        baseUrl: _kBase,
        token: 'old-token',
        scopes: const ['view'],
        httpClient: bridge.client(),
      );
      addTearDown(client.close);

      final result = await reloginWithSavedDevice(
        prefs,
        baseUrl: _kBase,
        client: client,
        httpClient: client.httpClient,
      );
      expect(result.approved, isTrue);
      expect(client.token, _kDeviceKey);
      expect(client.scopes, ['view', 'send', 'models', 'userFiles', 'hostFiles']);
      expect(client.harnessName, 'Bionic');
      expect(StopHoldStore.isHeld(prefs, _kBase), isFalse);
      final saved = ConnectionStore.load(prefs);
      expect(saved?.token, _kDeviceKey);
      expect(saved?.scopes, contains('send'));
      expect(DeviceIdentityStore.load(prefs, _kBase)?.token, _kDeviceKey);
    });
  });

  group('SessionScreen after Stop on the PC', () {
    testWidgets('stays quiet after Stop + Keep until Reconnect is tapped', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(prefs, _kBase, deviceId: 'dev_1', token: _kDeviceKey);
      final bridge = _FakeBridge();
      final fakes = <_FakeSse>[];
      final client = ApiClient(
        baseUrl: _kBase,
        token: _kDeviceKey,
        scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
        httpClient: bridge.client(),
        sseClientFactory: () {
          final f = _FakeSse();
          fakes.add(f);
          return f;
        },
      );

      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: SessionScreen(
          client: client,
          prefs: prefs,
          projectId: 'p1',
          projectName: 'No Project',
          sessionId: 's1',
          initialTitle: 'Проверка связи',
        ),
      ));
      await _settle(tester, 8);
      expect(fakes, hasLength(1));
      fakes.first.add('event: hello\ndata: {"protocol":1,"streamId":"s_test","version":"1.9.2","heartbeatMs":20000}\n\n');
      await _settle(tester, 3);
      expect(client.events.state.value, EventsState.live);
      expect(find.text('Hello from the transcript', findRichText: true), findsOneWidget);
      expect(find.text('Disconnected — remote control was stopped on the PC.'), findsNothing);

      // ■ Stop in the PC overlay: device.revoked is pushed, the device is on hold.
      bridge.authed = false;
      fakes.first.add('event: device.revoked\ndata: {"reason":"revoked"}\n\n');
      await _settle(tester, 3);
      await fakes.first.controller.close();
      await _settle(tester, 3);
      expect(find.text('Disconnected — remote control was stopped on the PC.'), findsOneWidget);
      expect(find.byKey(const ValueKey('session-reconnect')), findsOneWidget);
      expect(StopHoldStore.isHeld(prefs, _kBase), isTrue);

      // ✕ Keep releases the hold on the PC: the app must NOT talk to the PC
      // until the user asks it to.
      bridge.authed = true;
      final before = bridge.requests.length;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 2));
      }
      expect(bridge.requests.length, before, reason: 'no polling / silent login after Stop');
      expect(fakes, hasLength(1), reason: 'the SSE stream is not reopened on its own');
      expect(bridge.loginCalls, 0);

      // Explicit Reconnect: silent sign-in with the remembered device key.
      await tester.tap(find.byKey(const ValueKey('session-reconnect')));
      await _settle(tester, 8);
      expect(bridge.loginCalls, 1);
      expect(fakes, hasLength(2), reason: 'live stream restarted after Reconnect');
      fakes.last.add('event: hello\ndata: {"protocol":1,"streamId":"s_test2","version":"1.9.2","heartbeatMs":20000}\n\n');
      await _settle(tester, 4);
      expect(find.byKey(const ValueKey('session-reconnect')), findsNothing);
      expect(StopHoldStore.isHeld(prefs, _kBase), isFalse);
      expect(client.events.state.value, EventsState.live);

      await tester.pumpWidget(const SizedBox());
      client.close();
      await _settle(tester, 2);
    });

    testWidgets('with auto-reconnect on, signs back in by itself when the PC releases the hold', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs(autoReconnect: true));
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(prefs, _kBase, deviceId: 'dev_1', token: _kDeviceKey);
      final bridge = _FakeBridge();
      final fakes = <_FakeSse>[];
      final client = ApiClient(
        baseUrl: _kBase,
        token: _kDeviceKey,
        scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
        httpClient: bridge.client(),
        sseClientFactory: () {
          final f = _FakeSse();
          fakes.add(f);
          return f;
        },
      );

      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: SessionScreen(
          client: client,
          prefs: prefs,
          projectId: 'p1',
          projectName: 'No Project',
          sessionId: 's1',
          initialTitle: 'Проверка связи',
        ),
      ));
      await _settle(tester, 8);
      fakes.first.add('event: hello\ndata: {"protocol":1,"streamId":"s_test","version":"1.9.2","heartbeatMs":20000}\n\n');
      await _settle(tester, 3);
      expect(client.events.state.value, EventsState.live);

      bridge.authed = false;
      fakes.first.add('event: device.revoked\ndata: {"reason":"revoked"}\n\n');
      await _settle(tester, 3);
      await fakes.first.controller.close();
      await _settle(tester, 3);
      expect(find.byKey(const ValueKey('session-reconnect')), findsOneWidget);
      final afterStop = bridge.requests.length;

      // Still on hold: the automatic attempt is refused and nothing else happens.
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester, 6);
      expect(bridge.loginCalls, 1);
      expect(fakes, hasLength(1));
      expect(bridge.requests.sublist(afterStop), ['GET /api/auth/info', 'POST /api/auth/login']);

      // The PC keeps the device (✕): the next automatic attempt signs in.
      bridge.authed = true;
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester, 10);
      expect(bridge.loginCalls, 2);
      expect(fakes, hasLength(2));
      fakes.last.add('event: hello\ndata: {"protocol":1,"streamId":"s_test3","version":"1.9.2","heartbeatMs":20000}\n\n');
      await _settle(tester, 4);
      expect(find.byKey(const ValueKey('session-reconnect')), findsNothing);
      expect(client.events.state.value, EventsState.live);
      expect(StopHoldStore.isHeld(prefs, _kBase), isFalse);

      await tester.pumpWidget(const SizedBox());
      client.close();
      await _settle(tester, 2);
    });
  });

  group('HomeScreen after Stop on the PC', () {
    testWidgets('shows Disconnected on the PC, stops polling and reconnects on tap', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(prefs, _kBase, deviceId: 'dev_1', token: _kDeviceKey);
      final bridge = _FakeBridge();
      final fakes = <_FakeSse>[];
      final client = ApiClient(
        baseUrl: _kBase,
        token: _kDeviceKey,
        scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
        httpClient: bridge.client(),
        sseClientFactory: () {
          final f = _FakeSse();
          fakes.add(f);
          return f;
        },
      );

      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: HomeScreen(client: client, prefs: prefs, hostname: 'TestPC'),
      ));
      await _settle(tester, 10);
      expect(fakes, hasLength(1));
      fakes.first.add('event: hello\ndata: {"protocol":1,"streamId":"s_home","version":"1.9.2","heartbeatMs":20000}\n\n');
      await _settle(tester, 4);
      expect(find.text('Проверка связи'), findsOneWidget);

      bridge.authed = false;
      fakes.first.add('event: device.revoked\ndata: {"reason":"revoked"}\n\n');
      await _settle(tester, 3);
      await fakes.first.controller.close();
      await _settle(tester, 4);
      expect(find.text('Disconnected on the PC'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-reconnect')), findsOneWidget);
      expect(find.text('Reconnect'), findsOneWidget);
      expect(StopHoldStore.isHeld(prefs, _kBase), isTrue);

      // ✕ Keep on the PC: Home must stay quiet (no 5 s control polling, no login).
      bridge.authed = true;
      final before = bridge.requests.length;
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 2));
      }
      expect(bridge.requests.length, before, reason: 'no polling / silent login after Stop');
      expect(fakes, hasLength(1));
      expect(bridge.loginCalls, 0);

      await tester.tap(find.byKey(const ValueKey('home-reconnect')));
      await _settle(tester, 12);
      expect(bridge.loginCalls, 1);
      expect(fakes, hasLength(2));
      fakes.last.add('event: hello\ndata: {"protocol":1,"streamId":"s_home2","version":"1.9.2","heartbeatMs":20000}\n\n');
      await _settle(tester, 6);
      expect(find.text('Disconnected on the PC'), findsNothing);
      expect(find.text('Проверка связи'), findsOneWidget);
      expect(StopHoldStore.isHeld(prefs, _kBase), isFalse);

      await tester.pumpWidget(const SizedBox());
      client.close();
      await _settle(tester, 2);
    });
  });

  group('Cold start after Stop', () {
    testWidgets('does not sign in silently: connect screen shows the notice', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs(held: true));
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
      await _settle(tester, 4);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Remote control was stopped on the PC. Tap Connect to sign in again.'), findsOneWidget);
      expect(find.text('10.0.2.2:8787'), findsOneWidget);
      // No silent login was attempted (flutter_test would answer 400 -> error box).
      expect(find.textContaining('Could not reach'), findsNothing);
      expect(StopHoldStore.isHeld(prefs, _kBase), isTrue);
    });
  });

  group('Settings sheet', () {
    testWidgets('drawer Settings toggles auto-reconnect after Stop', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(baseUrl: _kBase, token: 'tok', scopes: const ['view']);
      var changes = 0;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(0.8)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => AppMenuDrawer(
              client: client,
              prefs: prefs,
              hostname: 'PC',
              onClose: () {},
              onConnectionInfo: () {},
              onGoToConnect: ({String? url}) {},
              onDisconnect: () {},
              onShowSettings: () => showAppSettingsSheet(ctx, prefs: prefs, onChanged: () => changes++),
            ),
          ),
        ),
      ));
      expect(find.byKey(const ValueKey('menu-settings')), findsOneWidget);
      expect(find.text('Auto-reconnect after Stop: off'), findsNothing,
          reason: 'the Settings row in the swipe menu has no secondary line');

      await tester.tap(find.byKey(const ValueKey('menu-settings')));
      await tester.pumpAndSettle();
      final sw = find.byKey(const ValueKey('settings-auto-reconnect'));
      expect(sw, findsOneWidget);
      expect(find.text('Auto-reconnect after Stop on the PC'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(sw).value, isFalse);

      await tester.ensureVisible(sw);
      await tester.pumpAndSettle();
      await tester.tap(sw);
      await tester.pumpAndSettle();
      expect(AppSettings.autoReconnectAfterStop(prefs), isTrue);
      expect(changes, 1);
      expect(tester.widget<SwitchListTile>(sw).value, isTrue);
    });
  });
}

Future<void> _settlePlain([int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await pumpEventQueue();
  }
}
