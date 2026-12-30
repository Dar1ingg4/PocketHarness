import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/session_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/composer.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';
const _cwd = r'D:\MyProject';
const _urlChannel = MethodChannel('plugins.flutter.io/url_launcher');

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Silently open SSE stream: events never arrive, the screen polls instead.
class _SilentSse extends http.BaseClient {
  final StreamController<List<int>> controller = StreamController<List<int>>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(controller.stream, 200, headers: {'content-type': 'text/event-stream'});
  }

  @override
  void close() {
    if (!controller.isClosed) controller.close();
    super.close();
  }
}

class _FakeBridge {
  _FakeBridge({this.readStatus = 200});

  final int readStatus;
  final List<Uri> requests = [];
  int hostReads = 0;
  int gatewayReads = 0;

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
              'session': {
                'id': 's1',
                'title': 'Links test',
                'status': 'idle',
                'updatedAt': 1700000000000,
                'workingDirectory': _cwd,
                'shellMode': 'autoReview',
              },
              'headEntryId': 'a0',
              'totalEntries': 1,
              'blocks': [
                {
                  'id': 'a0',
                  'kind': 'assistant',
                  'segments': [
                    {
                      'type': 'text',
                      'text': 'Here: [Example](https://example.com/docs), [todo](notes/todo.md) and '
                          '[shot](/api/projects/p1/files/k1).',
                    },
                  ],
                },
              ],
              'nextOlder': null,
            });
          case '/api/projects/p1/sessions/s1/queue':
            return _json({'ok': true, 'supported': true, 'items': []});
          case '/api/events/focus':
            return _json({'ok': true});
          case '/api/host-files/read':
            hostReads++;
            if (readStatus != 200) {
              return _json({'error': {'code': 'insufficient_scope', 'message': 'Host files permission is off'}}, readStatus);
            }
            return _json({
              'ok': true,
              'kind': 'text',
              'name': 'todo.md',
              'path': r'D:\MyProject\notes\todo.md',
              'size': 16,
              'mime': 'text/markdown',
              'text': '# Todo\nbuy milk',
              'truncated': false,
            });
          case '/api/projects/p1/files/k1':
            gatewayReads++;
            return http.Response.bytes(
              utf8.encode('# Gateway note\nhello from store'),
              200,
              headers: {'content-type': 'text/plain'},
            );
        }
        return _json({
          'error': {'code': 'not_found', 'message': 'nope'}
        }, 404);
      });
}

/// Pumps a few 50 ms frames so route and sheet animations finish.
Future<void> _settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Taps [label] inside the selectable transcript text (a link inside
/// SelectableText.rich is positioned through its RenderEditable).
Future<void> _tapLink(WidgetTester tester, String label) async {
  final editables = tester.allRenderObjects
      .whereType<RenderEditable>()
      .where((r) => r.plainText.contains(label))
      .toList();
  expect(editables, isNotEmpty, reason: 'no transcript text contains "$label"');
  final ro = editables.first;
  final start = ro.plainText.indexOf(label);
  final rect = ro.getLocalRectForCaret(TextPosition(offset: start + (label.length > 1 ? 1 : 0)));
  await tester.tapAt(ro.localToGlobal(rect.center));
  await _settle(tester, 3);
}

class _Session {
  _Session(this.client, this.sse);

  final ApiClient client;
  final _SilentSse sse;

  /// Tears the screen down inside the test body so no timers are left over
  /// for the test binding's end-of-test check.
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    client.close();
    sse.close();
    await _settle(tester, 2);
  }
}

Future<_Session> _pumpSession(WidgetTester tester, _FakeBridge bridge) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final sse = _SilentSse();
  final client = ApiClient(
    baseUrl: _kBase,
    token: 'phd_token',
    scopes: const ['view', 'send', 'hostFiles'],
    httpClient: bridge.client(),
    sseClientFactory: () => sse,
  );
  await tester.pumpWidget(MaterialApp(
    theme: buildAppTheme(),
    home: SessionScreen(
      client: client,
      prefs: prefs,
      projectId: 'p1',
      projectName: 'Links project',
      sessionId: 's1',
      initialTitle: 'Links test',
    ),
  ));
  await _settle(tester, 8);
  return _Session(client, sse);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final launches = <String>[];

  setUp(() {
    launches.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_urlChannel, (call) async {
      if (call.method == 'launch') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        launches.add(args['url'] as String);
        return true;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_urlChannel, null);
  });

  testWidgets('external link asks first and opens in the browser only after confirm', (tester) async {
    final bridge = _FakeBridge();
    final session = await _pumpSession(tester, bridge);

    // Tap the web link: a warning dialog shows the real destination, nothing launches yet.
    await _tapLink(tester, 'Example');
    await _settle(tester, 4);
    expect(find.byKey(const ValueKey('external-link-dialog')), findsOneWidget);
    expect(find.text('Open external link?'), findsOneWidget);
    expect(find.textContaining('example.com/docs', findRichText: true), findsWidgets);
    expect(launches, isEmpty);

    // Cancel keeps the browser closed.
    await tester.tap(find.text('Cancel'));
    await _settle(tester, 8);
    expect(find.byKey(const ValueKey('external-link-dialog')), findsNothing);
    expect(launches, isEmpty);

    // Confirm opens the URL in the external browser.
    await _tapLink(tester, 'Example');
    await _settle(tester, 4);
    await tester.tap(find.byKey(const ValueKey('external-link-open')));
    await _settle(tester, 6);
    expect(find.byKey(const ValueKey('external-link-dialog')), findsNothing);
    expect(launches, ['https://example.com/docs']);
    await session.dispose(tester);
  });

  testWidgets('local file link opens the file tab, minimizes to a strip under the composer and closes', (tester) async {
    final bridge = _FakeBridge();
    final session = await _pumpSession(tester, bridge);

    // A relative link resolves against the chat's working folder.
    await _tapLink(tester, 'todo');
    await _settle(tester, 8);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsOneWidget);
    expect(find.text('todo.md'), findsOneWidget);
    expect(find.textContaining('buy milk', findRichText: true), findsOneWidget);
    final read = bridge.requests.lastWhere((u) => u.path == '/api/host-files/read');
    expect(read.queryParameters['path'], 'notes/todo.md');
    expect(read.queryParameters['base'], _cwd);
    expect(find.byKey(const ValueKey('file-strip')), findsNothing);

    // Minimize: the sheet closes and a thin strip stays under the composer.
    await tester.tap(find.byKey(const ValueKey('file-tab-minimize')));
    await _settle(tester, 10);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsNothing);
    expect(find.byKey(const ValueKey('file-strip')), findsOneWidget);
    expect(find.text('todo.md'), findsOneWidget);
    final stripRect = tester.getRect(find.byKey(const ValueKey('file-strip')));
    final composerRect = tester.getRect(find.byType(ComposerBar));
    expect(stripRect.top, greaterThanOrEqualTo(composerRect.bottom - 0.5));
    expect(stripRect.height, lessThanOrEqualTo(40));

    // Tapping the strip brings the file tab back; the strip hides while it is open.
    await tester.tap(find.byKey(const ValueKey('file-strip')));
    await _settle(tester, 10);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsOneWidget);
    expect(find.textContaining('buy milk', findRichText: true), findsOneWidget);
    expect(find.byKey(const ValueKey('file-strip')), findsNothing);

    // Tapping outside the sheet minimizes it again instead of losing the file.
    await tester.tapAt(const Offset(10, 10));
    await _settle(tester, 10);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsNothing);
    expect(find.byKey(const ValueKey('file-strip')), findsOneWidget);

    // Opening another file link replaces the minimized file.
    await _tapLink(tester, 'shot');
    await _settle(tester, 8);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsOneWidget);
    expect(find.textContaining('hello from store', findRichText: true), findsOneWidget);
    expect(bridge.gatewayReads, 1);
    await tester.tap(find.byKey(const ValueKey('file-tab-minimize')));
    await _settle(tester, 10);
    expect(find.text('k1'), findsOneWidget);

    // The strip's × closes the file tab for good.
    await tester.tap(find.byKey(const ValueKey('file-strip-close')));
    await _settle(tester, 4);
    expect(find.byKey(const ValueKey('file-strip')), findsNothing);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsNothing);
    await session.dispose(tester);
  });

  testWidgets('file tab explains a missing host files permission instead of failing silently', (tester) async {
    final bridge = _FakeBridge(readStatus: 403);
    final session = await _pumpSession(tester, bridge);

    await _tapLink(tester, 'todo');
    await _settle(tester, 8);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('file-tab-error')), findsOneWidget);
    expect(find.text('This device cannot read files on the PC — the Host files permission is off'), findsOneWidget);
    expect(find.byKey(const ValueKey('file-tab-retry')), findsOneWidget);
    expect(bridge.hostReads, 1);

    // Closing the errored tab leaves no strip behind.
    await tester.tap(find.byKey(const ValueKey('file-tab-close')));
    await _settle(tester, 10);
    expect(find.byKey(const ValueKey('file-tab-sheet')), findsNothing);
    expect(find.byKey(const ValueKey('file-strip')), findsNothing);
    await session.dispose(tester);
  });
}
