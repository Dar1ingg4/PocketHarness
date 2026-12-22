import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/device_identity.dart';
import 'package:pocket_harness/widgets/menu_drawer.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Disconnect" in the app must tell the PC this device went offline so the
/// "Remote control active" overlay disappears promptly (the PC used to keep
/// showing the device as active while the old SSE stream was still open).
void main() {
  const base = 'http://10.0.2.2:8787';

  Future<(SharedPreferences, ApiClient, List<String>)> seed() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await ConnectionStore.save(
      prefs,
      const SavedConnection(
        baseUrl: base,
        token: 'phd_device_key',
        hostname: 'Test PC',
        scopes: ['view', 'send'],
        deviceName: 'Pixel',
        isMaster: false,
      ),
    );
    await DeviceIdentityStore.save(prefs, base, deviceId: 'dev_1', token: 'phd_device_key');
    final requests = <String>[];
    final mock = MockClient((req) async {
      requests.add('${req.method} ${req.url.path}');
      if (req.url.path == '/api/auth/disconnect' || req.url.path == '/api/auth/revoke-self') {
        expect(req.body.trim(), '{}');
        return http.Response(
          jsonEncode({'ok': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'error': {'code': 'not_found', 'message': 'nope'}}),
        404,
        headers: {'content-type': 'application/json'},
      );
    });
    final client = ApiClient(
      baseUrl: base,
      token: 'phd_device_key',
      scopes: const ['view', 'send'],
      httpClient: mock,
    );
    return (prefs, client, requests);
  }

  Future<void> openMenu(WidgetTester tester, SharedPreferences prefs, ApiClient client) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => handleDisconnect(ctx, client: client, prefs: prefs),
            child: const Text('open-menu'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open-menu'));
    await tester.pumpAndSettle();
  }

  testWidgets('plain Disconnect notifies the PC, closes the client and keeps the device remembered', (tester) async {
    final (prefs, client, requests) = await seed();
    await openMenu(tester, prefs, client);
    await tester.tap(find.widgetWithText(FilledButton, 'Disconnect'));
    await tester.pumpAndSettle();

    expect(requests, ['POST /api/auth/disconnect']);
    expect(ConnectionStore.load(prefs), isNull, reason: 'the local connection is cleared');
    expect(DeviceIdentityStore.load(prefs, base)?.token, 'phd_device_key',
        reason: 'plain Disconnect keeps the device key: the PC still remembers this phone');
    expect(find.text('Connect'), findsOneWidget, reason: 'back on the connect screen');
  });

  testWidgets('Revoke access revokes on the PC and forgets the device key', (tester) async {
    final (prefs, client, requests) = await seed();
    await openMenu(tester, prefs, client);
    await tester.tap(find.widgetWithText(TextButton, 'Revoke access'));
    await tester.pumpAndSettle();

    expect(requests, ['POST /api/auth/revoke-self']);
    expect(ConnectionStore.load(prefs), isNull);
    expect(DeviceIdentityStore.load(prefs, base), isNull);
    expect(find.text('Connect'), findsOneWidget);
  });

  testWidgets('openConnectScreen closes the old client so its SSE stream stops', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final tracker = _TrackingClient();
    final client = ApiClient(
      baseUrl: base,
      token: 'phd_device_key',
      scopes: const ['view', 'send'],
      httpClient: tracker,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => openConnectScreen(ctx, prefs, client),
            child: const Text('switch-host'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('switch-host'));
    await tester.pumpAndSettle();

    expect(tracker.closed, greaterThanOrEqualTo(1), reason: 'old client (SSE + HTTP) is closed');
    expect(find.text('Connect'), findsOneWidget);
  });
}

class _TrackingClient extends http.BaseClient {
  int closed = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(const Stream<List<int>>.empty(), 200);

  @override
  void close() {
    closed++;
  }
}
