import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/home_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

http.StreamedResponse _stream(http.Response res) => http.StreamedResponse(
      Stream.value(res.bodyBytes),
      res.statusCode,
      headers: res.headers,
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

/// Test gateway whose `/api/projects` answer is held until the test releases it
/// (so the request is still in flight when the user leaves the screen).
class _BridgeClient extends http.BaseClient {
  final Completer<http.StreamedResponse> projects = Completer<http.StreamedResponse>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    switch (request.url.path) {
      case '/api/auth/me':
        return _stream(_json({
          'ok': true,
          'deviceId': 'dev_1',
          'name': 'Phone',
          'scopes': ['view', 'send', 'models', 'userFiles', 'hostFiles'],
          'isMaster': false,
          'remembered': true,
        }));
      case '/api/health':
        return _stream(_json({
          'ok': true,
          'hostname': 'TestPC',
          'version': '2.2.1',
          'projects': 1,
          'harness': {
            'id': 'bionic',
            'name': 'Bionic',
            'capabilities': ['send', 'interrupt', 'models', 'newChat', 'queue', 'slashCommands'],
          },
        }));
      case '/api/control/status':
        return _stream(_json({
          'ok': true,
          'available': true,
          'connected': true,
          'ui': {
            'active': false,
            'composer': {'sessionId': '', 'primaryLabel': 'Send', 'editorText': '', 'model': '', 'reasoning': ''},
            'pending': null,
            'tabs': <String>[],
          },
        }));
      case '/api/projects':
        return projects.future;
    }
    return _stream(_json({'error': {'code': 'not_found', 'message': 'nope'}}, 404));
  }
}

void main() {
  test('requests after close fail as a silent client_closed ApiException', () async {
    final client = ApiClient(
      baseUrl: _kBase,
      token: 't',
      httpClient: MockClient((_) async => _json({'ok': true})),
    );
    client.close();
    expect(client.isClosed, isTrue);
    await expectLater(
      client.projects(),
      throwsA(isA<ApiException>()
          .having((e) => e.code, 'code', 'client_closed')
          .having((e) => e.toString(), 'message', isNot(contains('ClientException')))),
    );
  });

  testWidgets('switching host while a request is in flight shows no error on the connect screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final bridge = _BridgeClient();
    final sse = _SilentSse();
    final client = ApiClient(
      baseUrl: _kBase,
      token: 'phd_token',
      scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
      httpClient: bridge,
      sseClientFactory: () => sse,
    );

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: HomeScreen(client: client, prefs: prefs, hostname: 'TestPC'),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump();
    }

    // Swipe menu → Change host / add host (a fresh Connect screen replaces Home).
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Change host / add host'), findsOneWidget);
    await tester.tap(find.text('Change host / add host'));
    await tester.pump();

    // The old client is closed; the held /api/projects request now fails while
    // the Home route is still animating out.
    expect(client.isClosed, isTrue);
    bridge.projects.completeError(
      http.ClientException('HTTP request failed. Client is already closed.', Uri.parse('$_kBase/api/projects')),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(find.text('Connect'), findsOneWidget, reason: 'the connect screen is shown');
    expect(find.textContaining('ClientException'), findsNothing);
    expect(find.text('Connection closed'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);

    await tester.pumpWidget(const SizedBox());
    client.close();
    if (!sse.controller.isClosed) await sse.controller.close();
    await tester.pump();
  });
}
