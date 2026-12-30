import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/session_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';
const _platformChannel = MethodChannel('dev.pocketharness.app/platform');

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

class _FakeBridge {
  final List<Uri> requests = [];
  int exportStatus = 200;

  http.Client client() => MockClient((req) async {
        requests.add(req.url);
        final path = req.url.path;
        switch (path) {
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
          case '/api/projects/p1/sessions/s1/blocks':
            return _json({
              'unchanged': false,
              'session': {'id': 's1', 'title': 'Export test', 'status': 'idle', 'updatedAt': 1700000000000},
              'headEntryId': 'a0',
              'totalEntries': 1,
              'blocks': [
                {
                  'id': 'a0',
                  'kind': 'assistant',
                  'segments': [
                    {'type': 'text', 'text': 'Hello export'},
                  ],
                },
              ],
              'nextOlder': null,
            });
          case '/api/projects/p1/sessions/s1/queue':
            return _json({'ok': true, 'supported': true, 'items': []});
          case '/api/events/focus':
            return _json({'ok': true});
          case '/api/projects/p1/sessions/s1/export':
            if (exportStatus != 200) {
              return _json({'error': {'code': 'internal_error', 'message': 'export failed'}}, exportStatus);
            }
            final fmt = req.url.queryParameters['format'] ?? 'md';
            if (fmt == 'json') {
              return http.Response.bytes(
                utf8.encode(jsonEncode({'ok': true, 'format': 'pocketharness-export', 'blocks': []})),
                200,
                headers: {
                  'content-type': 'application/json; charset=utf-8',
                  'content-disposition': 'attachment; filename="export-test-s1.json"',
                },
              );
            }
            return http.Response.bytes(
              utf8.encode('# Export test\n\n## Assistant\n\nHello export\n'),
              200,
              headers: {
                'content-type': 'text/markdown; charset=utf-8',
                'content-disposition': 'attachment; filename="export-test-s1.md"',
              },
            );
        }
        return _json({
          'error': {'code': 'not_found', 'message': 'nope'}
        }, 404);
      });
}

Future<void> _settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final shared = <Map<String, dynamic>>[];

  setUp(() {
    shared.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_platformChannel, (call) async {
      if (call.method == 'shareDocument') {
        shared.add(Map<String, dynamic>.from(call.arguments as Map));
        return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_platformChannel, null);
  });

  test('ApiClient.exportSession returns the document and the server file name', () async {
    final bridge = _FakeBridge();
    final client = ApiClient(baseUrl: _kBase, token: 't', scopes: const ['view'], httpClient: bridge.client());
    final md = await client.exportSession('p1', 's1');
    expect(md.format, 'md');
    expect(md.fileName, 'export-test-s1.md');
    expect(md.text, contains('## Assistant'));
    expect(bridge.requests.last.queryParameters['format'], 'md');

    final js = await client.exportSession('p1', 's1', format: 'json');
    expect(js.format, 'json');
    expect(js.fileName, 'export-test-s1.json');
    expect(jsonDecode(js.text), containsPair('format', 'pocketharness-export'));
    expect(bridge.requests.last.queryParameters['format'], 'json');
    client.close();
  });

  testWidgets('session menu exports the chat as Markdown or JSON through the share sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final bridge = _FakeBridge();
    final sse = _SilentSse();
    final client = ApiClient(
      baseUrl: _kBase,
      token: 'phd_token',
      scopes: const ['view', 'send'],
      httpClient: bridge.client(),
      sseClientFactory: () => sse,
    );
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: SessionScreen(
        client: client,
        prefs: prefs,
        projectId: 'p1',
        projectName: 'Proj',
        sessionId: 's1',
        initialTitle: 'Export test',
      ),
    ));
    await _settle(tester, 8);

    // Markdown export
    expect(find.byKey(const ValueKey('session-export-menu')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('session-export-menu')));
    await _settle(tester, 4);
    expect(find.text('Export as Markdown (.md)'), findsOneWidget);
    expect(find.text('Export as JSON (.json)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('session-export-md')));
    await _settle(tester, 8);
    expect(shared, hasLength(1));
    expect(shared.first['name'], 'export-test-s1.md');
    expect(shared.first['mime'], 'text/markdown');
    expect(shared.first['text'], contains('Hello export'));
    expect(bridge.requests.last.queryParameters['format'], 'md');

    // JSON export
    await tester.tap(find.byKey(const ValueKey('session-export-menu')));
    await _settle(tester, 4);
    await tester.tap(find.byKey(const ValueKey('session-export-json')));
    await _settle(tester, 8);
    expect(shared, hasLength(2));
    expect(shared.last['name'], 'export-test-s1.json');
    expect(shared.last['mime'], 'application/json');
    expect(bridge.requests.last.queryParameters['format'], 'json');

    // Gateway error -> a readable snackbar, nothing shared.
    bridge.exportStatus = 500;
    await tester.tap(find.byKey(const ValueKey('session-export-menu')));
    await _settle(tester, 4);
    await tester.tap(find.byKey(const ValueKey('session-export-md')));
    await _settle(tester, 8);
    expect(shared, hasLength(2));
    expect(find.textContaining('Could not export the chat'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    client.close();
    sse.close();
    await _settle(tester, 2);
  });
}
