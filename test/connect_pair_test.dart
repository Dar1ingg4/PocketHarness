import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    HttpOverrides.global = null;
  });

  group('ApiClient.requestAccess with a pairing code', () {
    late HttpServer server;
    late List<Map<String, dynamic>> seen;
    late String base;
    String? reply;

    setUp(() async {
      seen = [];
      reply = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decoder.bind(req).join();
        final j = body.trim().isEmpty ? {} : Map<String, dynamic>.from(jsonDecode(body) as Map);
        seen.add({'path': req.uri.path, 'body': j});
        req.response.headers.contentType = ContentType.json;
        if (reply != null) {
          req.response.statusCode = 401;
          req.response.write(reply);
        } else {
          req.response.write(jsonEncode({'ok': true, 'requestId': 'r1', 'pollToken': 'p1', 'expiresAt': 123}));
        }
        await req.response.close();
      });
      base = 'http://127.0.0.1:${server.port}';
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('sends pairCode instead of the password when a code is present', () async {
      final req = await ApiClient.requestAccess(
        baseUrl: base,
        pairCode: 'ABCD-2345',
        deviceName: 'Pixel',
        platform: 'android',
        clientId: 'e' * 32,
      );
      expect(req.requestId, 'r1');
      expect(seen.last['path'], '/api/auth/request');
      expect(seen.last['body']['pairCode'], 'ABCD-2345');
      expect(seen.last['body'].containsKey('password'), isFalse);
      expect(seen.last['body']['clientId'], 'e' * 32);
    });

    test('without a pairCode sends the password as before', () async {
      await ApiClient.requestAccess(
        baseUrl: base,
        password: 'secret-1214',
        deviceName: 'Pixel',
        platform: 'android',
        clientId: 'e' * 32,
      );
      expect(seen.last['body']['password'], 'secret-1214');
      expect(seen.last['body'].containsKey('pairCode'), isFalse);
    });

    test('bad_pair_code becomes a clear message about the QR code', () async {
      reply = jsonEncode({
        'error': {'code': 'bad_pair_code', 'message': 'The pairing code is wrong or expired.'}
      });
      try {
        await ApiClient.requestAccess(
          baseUrl: base,
          pairCode: 'ZZZZ-9999',
          deviceName: 'Pixel',
          platform: 'android',
          clientId: 'e' * 32,
        );
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.code, 'bad_pair_code');
        expect(e.statusCode, 401);
        expect(e.message, contains('pairing code'));
        expect(e.message, contains('QR'));
      }
    });

    test('a 429 from the pairing code limiter is explained', () async {
      reply = jsonEncode({
        'error': {'code': 'too_many_attempts', 'message': 'Too many wrong pairing codes.'}
      });
      try {
        await ApiClient.requestAccess(
          baseUrl: base,
          pairCode: 'ZZZZ-9999',
          deviceName: 'Pixel',
          platform: 'android',
          clientId: 'e' * 32,
        );
        fail('expected ApiException');
      } on ApiException catch (e) {
        expect(e.code, 'too_many_attempts');
        expect(e.message, contains('Too many'));
      }
    });
  });

  group('ConnectScreen pairing entry points', () {
    testWidgets('offers Scan QR code and Find hosts on Wi-Fi', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('connect-scan-qr')), findsOneWidget);
      expect(find.text('Scan QR code'), findsOneWidget);
      expect(find.byKey(const Key('connect-find-hosts')), findsOneWidget);
      expect(find.text('Find hosts on Wi-Fi'), findsOneWidget);
      // The address-only flow is unchanged.
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Remote-control password'), findsNothing);
    });
  });
}
