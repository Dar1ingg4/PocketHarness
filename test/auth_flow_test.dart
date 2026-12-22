import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/device_identity.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    HttpOverrides.global = null;
  });

  group('DeviceIdentityStore', () {
    test('clientId is random, stable and 32 hex chars', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = await DeviceIdentityStore.clientId(prefs);
      final b = await DeviceIdentityStore.clientId(prefs);
      expect(a, matches(RegExp(r'^[a-f0-9]{32}$')));
      expect(b, a);
    });

    test('keeps the device key per host, normalising the address', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(DeviceIdentityStore.load(prefs, '10.0.2.2:8787'), isNull);

      await DeviceIdentityStore.save(prefs, 'http://10.0.2.2:8787/', deviceId: 'dev_1', token: 'phd_key_1');
      final c = DeviceIdentityStore.load(prefs, '10.0.2.2:8787');
      expect(c, isNotNull);
      expect(c!.deviceId, 'dev_1');
      expect(c.token, 'phd_key_1');

      // Another host has its own identity.
      await DeviceIdentityStore.save(prefs, '100.122.34.95:8787', deviceId: 'dev_2', token: 'phd_key_2');
      expect(DeviceIdentityStore.load(prefs, '10.0.2.2:8787')!.token, 'phd_key_1');
      expect(DeviceIdentityStore.load(prefs, '100.122.34.95:8787')!.token, 'phd_key_2');

      // Saving again without a deviceId keeps the old one.
      await DeviceIdentityStore.save(prefs, '10.0.2.2:8787', token: 'phd_key_1b');
      final again = DeviceIdentityStore.load(prefs, '10.0.2.2:8787')!;
      expect(again.token, 'phd_key_1b');
      expect(again.deviceId, 'dev_1');

      await DeviceIdentityStore.remove(prefs, '10.0.2.2:8787');
      expect(DeviceIdentityStore.load(prefs, '10.0.2.2:8787'), isNull);
      expect(DeviceIdentityStore.load(prefs, '100.122.34.95:8787'), isNotNull);
    });
  });

  group('AccessPollResult (login answer)', () {
    test('parses password_required and approved answers', () {
      final need = AccessPollResult.fromJson({'ok': true, 'status': 'password_required'});
      expect(need.status, 'password_required');
      expect(need.token, isNull);

      final ok = AccessPollResult.fromJson({
        'ok': true,
        'status': 'approved',
        'token': 'phd_abc',
        'scopes': ['view', 'send'],
        'deviceId': 'dev_9',
        'remembered': true,
      });
      expect(ok.status, 'approved');
      expect(ok.token, 'phd_abc');
      expect(ok.scopes, ['view', 'send']);
      expect(ok.deviceId, 'dev_9');
      expect(ok.remembered, isTrue);
    });
  });

  group('ApiClient auth', () {
    late HttpServer server;
    late List<Map<String, dynamic>> seen;
    late String base;

    setUp(() async {
      seen = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decoder.bind(req).join();
        Map<String, dynamic> j = {};
        if (body.trim().isNotEmpty) j = Map<String, dynamic>.from(jsonDecode(body) as Map);
        seen.add({'path': req.uri.path, 'method': req.method, 'auth': req.headers.value('authorization') ?? '', 'body': j});
        req.response.headers.contentType = ContentType.json;
        if (req.uri.path == '/api/auth/login') {
          if (j['token'] == 'phd_remembered') {
            req.response.write(jsonEncode({
              'ok': true,
              'status': 'approved',
              'token': 'phd_remembered',
              'scopes': ['view', 'send'],
              'deviceId': 'dev_1',
              'remembered': true,
            }));
          } else {
            req.response.write(jsonEncode({'ok': true, 'status': 'password_required'}));
          }
        } else if (req.uri.path == '/api/auth/request') {
          req.response.write(jsonEncode({'ok': true, 'requestId': 'r1', 'pollToken': 'p1', 'expiresAt': 123}));
        } else if (req.uri.path == '/api/auth/disconnect') {
          req.response.write(jsonEncode({'ok': true}));
        } else if (req.uri.path == '/api/auth/revoke-self') {
          req.response.write(jsonEncode({'ok': true}));
        } else {
          req.response.statusCode = 404;
          req.response.write(jsonEncode({'error': {'code': 'not_found', 'message': 'nope'}}));
        }
        await req.response.close();
      });
      base = 'http://127.0.0.1:${server.port}';
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('login sends clientId + saved device key and parses both answers', () async {
      final approved = await ApiClient.login(baseUrl: base, clientId: 'c' * 32, token: 'phd_remembered');
      expect(approved.status, 'approved');
      expect(approved.token, 'phd_remembered');
      expect(approved.remembered, isTrue);
      expect(approved.scopes, ['view', 'send']);
      expect(seen.last['path'], '/api/auth/login');
      expect(seen.last['body'], {'clientId': 'c' * 32, 'token': 'phd_remembered'});

      final need = await ApiClient.login(baseUrl: base, clientId: 'c' * 32);
      expect(need.status, 'password_required');
      expect(need.token, isNull);
      expect(seen.last['body'], {'clientId': 'c' * 32});

      final wrong = await ApiClient.login(baseUrl: base, clientId: 'c' * 32, token: 'phd_old');
      expect(wrong.status, 'password_required');
    });

    test('requestAccess sends the password and the phone clientId', () async {
      final req = await ApiClient.requestAccess(
        baseUrl: base,
        password: 'secret-1214',
        deviceName: 'Pixel',
        platform: 'android',
        clientId: 'd' * 32,
      );
      expect(req.requestId, 'r1');
      expect(seen.last['body']['clientId'], 'd' * 32);
      expect(seen.last['body']['password'], 'secret-1214');
    });

    test('disconnectSelf tells the PC the device went offline (keeps the key)', () async {
      final client = ApiClient(baseUrl: base, token: 'phd_remembered');
      addTearDown(client.close);
      await client.disconnectSelf();
      expect(seen.last['path'], '/api/auth/disconnect');
      expect(seen.last['method'], 'POST');
      expect(seen.last['auth'], 'Bearer phd_remembered');
    });

    test('revokeSelf posts with the device bearer token', () async {
      final client = ApiClient(baseUrl: base, token: 'phd_remembered');
      addTearDown(client.close);
      await client.revokeSelf();
      expect(seen.last['path'], '/api/auth/revoke-self');
      expect(seen.last['auth'], 'Bearer phd_remembered');
    });
  });

  group('ConnectScreen', () {
    testWidgets('starts with just the address + Connect (no password, no master token)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Remote-control password'), findsNothing);
      expect(find.text('Access token'), findsNothing);
      expect(find.text('Master token'), findsNothing);

      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the PC address (IP and port), e.g. 100.64.0.10:8787'), findsOneWidget);
    });

    testWidgets('shows the password request only when the PC does not remember the device', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(MaterialApp(
        home: ConnectScreen(prefs: prefs, initialUrl: '10.0.2.2:8787', initialNeedPassword: true),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Remote-control password'), findsOneWidget);
      expect(find.text('Request access'), findsOneWidget);
      expect(find.textContaining('does not remember this device'), findsOneWidget);
    });
  });
}
