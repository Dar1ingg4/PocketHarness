import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/host_hub.dart';
import 'package:pocket_harness/notification_center.dart';
import 'package:pocket_harness/notifications.dart';
import 'package:pocket_harness/saved_hosts.dart';
import 'package:pocket_harness/screens/host_root.dart';
import 'package:pocket_harness/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _baseA = 'http://10.0.0.1:8787';
const _baseB = 'http://10.0.0.2:8787';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

class _SilentSse extends http.BaseClient {
  final StreamController<List<int>> controller = StreamController<List<int>>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(controller.stream, 200, headers: {'content-type': 'text/event-stream'});

  @override
  void close() {
    if (!controller.isClosed) controller.close();
    super.close();
  }
}

/// Minimal gateway for one PC (empty chat list).
http.Client _gateway(String hostname) => MockClient((req) async {
      switch (req.url.path) {
        case '/api/auth/me':
          return _json({
            'ok': true,
            'deviceId': 'dev_1',
            'name': 'Phone',
            'scopes': ['view', 'send', 'models', 'userFiles', 'hostFiles'],
            'isMaster': false,
            'remembered': true,
          });
        case '/api/health':
          return _json({
            'ok': true,
            'hostname': hostname,
            'version': '2.7.0',
            'projects': 0,
            'harness': {
              'id': 'bionic',
              'name': 'Bionic',
              'capabilities': ['send', 'interrupt', 'models', 'newChat', 'queue', 'slashCommands'],
            },
          });
        case '/api/control/status':
          return _json({
            'ok': true,
            'available': true,
            'connected': true,
            'ui': {
              'active': false,
              'composer': {'sessionId': '', 'primaryLabel': 'Send', 'editorText': '', 'model': '', 'reasoning': ''},
              'pending': null,
              'tabs': <String>[],
            },
          });
        case '/api/projects':
          return _json({'projects': <Object>[]});
      }
      return _json({
        'error': {'code': 'not_found', 'message': 'nope'},
      }, 404);
    });

class _FakeNotifications extends PhNotifications {
  _FakeNotifications() : super(const MethodChannel('test/multihost-notifications'));

  void Function(Map<String, dynamic> action)? handler;

  @override
  void setActionHandler(void Function(Map<String, dynamic> action)? h) {
    handler = h;
  }

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> show({
    required int id,
    required String title,
    String body = '',
    String? bigText,
    List<PhNotificationAction> actions = const [],
    Map<String, String> payload = const {},
    bool ongoing = false,
    bool autoCancel = true,
    bool silentUpdate = false,
  }) async =>
      true;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAllAlerts() async {}

  @override
  Future<bool> startService({required String title, required String body}) async => true;

  @override
  Future<bool> updateService({required String title, required String body}) async => true;

  @override
  Future<void> stopService() async {}

  @override
  Future<List<Map<String, dynamic>>> consumePending() async => const [];
}

void main() {
  tearDown(() {
    final hub = HostHub.instance;
    for (final h in List<HubHost>.of(hub.hosts)) {
      hub.remove(h.baseUrl);
    }
  });

  test('host hub keeps the previous PC alive when switching and disposes only the removed one', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final hub = HostHub.instance;

    final a = ApiClient(baseUrl: _baseA, token: 't', httpClient: _gateway('PC-A'));
    final b = ApiClient(baseUrl: _baseB, token: 't', httpClient: _gateway('PC-B'));

    final ha = hub.register(client: a, prefs: prefs, hostname: 'PC-A', hostId: 'h-a');
    final hb = hub.register(client: b, prefs: prefs, hostname: 'PC-B', hostId: 'h-b');
    expect(hub.hosts, [ha, hb]);
    expect(hub.active, same(hb));
    expect(a.isClosed, isFalse, reason: 'signing in to a second PC keeps the first one connected');

    hub.activate(ha.baseUrl, navigate: false);
    expect(hub.active, same(ha));
    expect(b.isClosed, isFalse);

    expect(hub.isConnected(_baseA), isTrue);
    expect(hub.isConnected(_baseB), isTrue);
    // A saved host is recognised by the PC's stable id even through its other address.
    expect(hub.hostFor('http://192.168.1.50:8787', hostId: 'h-b'), same(hb));

    // Signing in again to the same address replaces the old connection.
    final a2 = ApiClient(baseUrl: _baseA, token: 't2', httpClient: _gateway('PC-A'));
    final ha2 = hub.register(client: a2, prefs: prefs, hostname: 'PC-A');
    expect(ha2, isNot(same(ha)));
    expect(a.isClosed, isTrue);
    expect(a2.isClosed, isFalse);
    expect(hub.hosts, [hb, ha2]);

    // Disconnecting the active PC drops only that connection.
    expect(hub.remove(ha2.baseUrl), isTrue);
    expect(a2.isClosed, isTrue);
    expect(b.isClosed, isFalse);
    expect(hub.hosts, [hb]);
    expect(hub.active, isNull);
    expect(hub.remove(_baseA), isFalse, reason: 'already removed');
  });

  test('notification actions are routed to the host they came from', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifA = _FakeNotifications();
    final notifB = _FakeNotifications();
    final sseA = _SilentSse();
    final sseB = _SilentSse();
    final a = ApiClient(
      baseUrl: _baseA,
      token: 't',
      scopes: const ['view', 'send'],
      httpClient: _gateway('PC-A'),
      sseClientFactory: () => sseA,
    );
    final b = ApiClient(
      baseUrl: _baseB,
      token: 't',
      scopes: const ['view', 'send'],
      httpClient: _gateway('PC-B'),
      sseClientFactory: () => sseB,
    );
    final ca = NotificationCenter(client: a, prefs: prefs, hostname: 'PC-A', notifications: notifA);
    final cb = NotificationCenter(client: b, prefs: prefs, hostname: 'PC-B', notifications: notifB);
    await ca.start();
    await cb.start();

    final openedA = <SessionRef>[];
    final openedB = <SessionRef>[];
    final subA = ca.openRequests.listen(openedA.add);
    final subB = cb.openRequests.listen(openedB.add);

    // The tap payload carries the host; the shared dispatcher picks center B.
    notifB.handler!({
      'action': 'open',
      'kind': 'finished',
      'host': _baseB,
      'projectId': 'p1',
      'sessionId': 's1',
      'notifId': '${sessionNotificationId('s1')}',
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(openedB, hasLength(1));
    expect(openedB.single.sessionId, 's1');
    expect(openedA, isEmpty);

    // A payload without a host still falls back to the last started center.
    notifA.handler!({
      'action': 'open',
      'kind': 'finished',
      'projectId': 'p2',
      'sessionId': 's2',
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(openedB, hasLength(2));
    expect(openedB.last.sessionId, 's2');

    // Disposing one host keeps the shared handler for the other one.
    ca.dispose();
    expect(notifB.handler, isNotNull);
    cb.dispose();
    expect(notifB.handler, isNull);

    await subA.cancel();
    await subB.cancel();
    a.close();
    b.close();
    if (!sseA.controller.isClosed) await sseA.controller.close();
    if (!sseB.controller.isClosed) await sseB.controller.close();
  });

  testWidgets('quick connect switches to a PC that is already connected in the background', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await HostStore.add(prefs, const SavedHost(name: 'Alpha', address: '10.0.0.1:8787'));
    await HostStore.add(prefs, const SavedHost(name: 'Beta', address: '10.0.0.2:8787'));

    final hub = HostHub.instance;
    final sseA = _SilentSse();
    final sseB = _SilentSse();
    final a = ApiClient(
      baseUrl: _baseA,
      token: 't',
      scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
      httpClient: _gateway('PC-Alpha'),
      sseClientFactory: () => sseA,
    );
    final b = ApiClient(
      baseUrl: _baseB,
      token: 't',
      scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
      httpClient: _gateway('PC-Beta'),
      sseClientFactory: () => sseB,
    );
    final ha = hub.register(client: a, prefs: prefs, hostname: 'PC-Alpha');
    final hb = hub.register(client: b, prefs: prefs, hostname: 'PC-Beta');
    expect(hub.active, same(hb));

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      navigatorKey: hub.navigatorKey,
      home: HostRoot(prefs: prefs),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    // Drawer → Quick connect: Alpha is connected in the background (cloud
    // icon, "Connected"), Beta is on screen right now (check icon).
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done_rounded), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    expect(find.textContaining('Connected'), findsWidgets);

    await tester.tap(find.text('Alpha'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(hub.active, same(ha));
    expect(a.isClosed, isFalse, reason: 'both connections stay alive after switching');
    expect(b.isClosed, isFalse);

    // Cleanup: removing the hosts disposes their centers (no pending timers).
    await tester.pumpWidget(const SizedBox());
    hub.remove(_baseA);
    hub.remove(_baseB);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    if (!sseA.controller.isClosed) await sseA.controller.close();
    if (!sseB.controller.isClosed) await sseB.controller.close();
    await tester.pump();
  });
}
