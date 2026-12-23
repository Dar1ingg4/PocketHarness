import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/drafts.dart';
import 'package:pocket_harness/screens/session_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// A long transcript (40 blocks) so the list is scrollable.
List<Map<String, dynamic>> _blocks() {
  final out = <Map<String, dynamic>>[];
  for (var i = 0; i < 20; i++) {
    out.add({
      'id': 'u$i',
      'kind': 'user',
      'text': 'User message number $i with some words to fill the bubble and take a couple of lines.',
    });
    out.add({
      'id': 'a$i',
      'kind': 'assistant',
      'segments': [
        {
          'type': 'text',
          'text': 'Assistant answer number $i. ${'This is a fairly long paragraph so the transcript is taller than the screen. ' * 2}',
        },
      ],
    });
  }
  return out;
}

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
  int blockCalls = 0;

  http.Client client() => MockClient((req) async {
        final path = req.url.path;
        switch (path) {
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
          case '/api/projects/p1/sessions/s1/blocks':
            blockCalls++;
            if (blockCalls == 1) {
              return _json({
                'unchanged': false,
                'session': {'id': 's1', 'title': 'UX test', 'status': 'idle', 'updatedAt': 1700000000000},
                'headEntryId': 'a19',
                'totalEntries': 40,
                'blocks': _blocks(),
                'nextOlder': null,
              });
            }
            return _json({
              'unchanged': true,
              'session': {'id': 's1', 'title': 'UX test', 'status': 'idle', 'updatedAt': 1700000000000},
              'headEntryId': 'a19',
              'totalEntries': 40,
              'blocks': <Map<String, dynamic>>[],
              'nextOlder': null,
            });
          case '/api/projects/p1/sessions/s1/queue':
            return _json({'ok': true, 'supported': true, 'items': []});
          case '/api/events/focus':
            return _json({'ok': true});
        }
        return _json({
          'error': {'code': 'not_found', 'message': 'nope'}
        }, 404);
      });
}

Future<void> _settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump();
  }
}

void main() {
  testWidgets('restores the draft, copies on long press and jumps to latest', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await DraftStore.save(prefs, _kBase, 'p1', 's1', 'Unfinished prompt from yesterday');

    final sse = _SilentSse();
    final client = ApiClient(
      baseUrl: _kBase,
      token: 'phd_token',
      scopes: const ['view', 'send'],
      httpClient: _FakeBridge().client(),
      sseClientFactory: () => sse,
    );

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: SessionScreen(
        client: client,
        prefs: prefs,
        projectId: 'p1',
        projectName: 'No Project',
        sessionId: 's1',
        initialTitle: 'UX test',
      ),
    ));
    await _settle(tester, 8);

    // 1. Draft restored into the composer.
    expect(find.text('Unfinished prompt from yesterday'), findsOneWidget);
    // The transcript is rendered.
    expect(find.textContaining('Assistant answer number 19', findRichText: true), findsOneWidget);

    // 2. Message text is selectable: a long press selects a part of it
    //    (instead of copying the whole message) and opens the Copy toolbar.
    expect(find.byType(SelectableText), findsWidgets);
    await tester.longPress(find.textContaining('Assistant answer number 19', findRichText: true));
    await tester.pump();
    expect(find.text('Copy'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.tapAt(const Offset(1, 1));
    await tester.pump(const Duration(seconds: 5));

    // 3. Scrolled up -> "Jump to latest" pill appears; tapping it returns to the bottom.
    expect(find.byKey(const Key('session-jump-latest')), findsNothing);
    await tester.drag(find.byType(ListView).first, const Offset(0, 700));
    await _settle(tester, 4);
    expect(find.byKey(const Key('session-jump-latest')), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-jump-latest')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _settle(tester, 4);
    expect(find.byKey(const Key('session-jump-latest')), findsNothing);

    await tester.pumpWidget(const SizedBox());
    client.close();
    sse.close();
    await _settle(tester, 2);
  });
}
