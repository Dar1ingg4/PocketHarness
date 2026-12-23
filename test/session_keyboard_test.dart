import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/session_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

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

http.Client _bridge() => MockClient((req) async {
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
              'title': 'Keyboard test',
              'status': 'idle',
              'updatedAt': 1700000000000,
              'shellMode': 'autoReview',
            },
            'headEntryId': 'a0',
            'totalEntries': 1,
            'blocks': [
              {'id': 'a0', 'kind': 'assistant', 'segments': [{'type': 'text', 'text': 'Hello'}]},
            ],
            'nextOlder': null,
          });
        case '/api/projects/p1/sessions/s1/queue':
          return _json({'ok': true, 'supported': true, 'items': []});
        case '/api/events/focus':
          return _json({'ok': true});
      }
      return _json({'error': {'code': 'not_found', 'message': 'nope'}}, 404);
    });

bool _composerFocused(WidgetTester tester) {
  final fields = find.byType(EditableText);
  for (final e in fields.evaluate()) {
    final w = e.widget as EditableText;
    if (w.focusNode.hasFocus) return true;
  }
  return false;
}

Future<void> _pumpFor(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Unmounts the screen so its polling/draft timers are cancelled before the
/// test framework checks for pending timers.
Future<void> _closeSession(WidgetTester tester, ({ApiClient client, _SilentSse sse}) app) async {
  // Let one-shot focus timers (the 380 ms "keep the newest message in view"
  // delay) elapse before the screen is torn down.
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  app.client.close();
  app.sse.close();
  await tester.pump();
}

Future<({ApiClient client, _SilentSse sse})> _openSession(WidgetTester tester, {int textScale = 80}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final sse = _SilentSse();
  final client = ApiClient(
    baseUrl: _kBase,
    token: 'phd_token',
    scopes: const ['view', 'send', 'models', 'admin'],
    httpClient: _bridge(),
    sseClientFactory: () => sse,
  );
  await tester.pumpWidget(MaterialApp(
    theme: buildAppTheme(),
    builder: (ctx, child) => MediaQuery(
      data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(textScale / 100)),
      child: child!,
    ),
    home: SessionScreen(
      client: client,
      prefs: prefs,
      projectId: 'p1',
      projectName: 'No Project',
      sessionId: 's1',
      initialTitle: 'Keyboard test',
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump();
  }
  return (client: client, sse: sse);
}

void main() {
  testWidgets('closing the swipe menu does not bring the keyboard back', (tester) async {
    final app = await _openSession(tester);

    // User types: the composer has focus and the keyboard is up.
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await _pumpFor(tester, 250);
    expect(_composerFocused(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    // Open the menu with the burger button.
    await tester.tap(find.byTooltip('Menu'));
    await _pumpFor(tester, 600);
    expect(find.text('Connection & access'), findsOneWidget);

    // Close the menu by tapping outside (barrier).
    await tester.tapAt(const Offset(395, 400));
    await _pumpFor(tester, 600);
    expect(find.text('Connection & access'), findsNothing);
    expect(_composerFocused(tester), isFalse, reason: 'focus must not return to the composer');
    expect(tester.testTextInput.isVisible, isFalse, reason: 'the keyboard must stay hidden');
    await _pumpFor(tester, 300);
    expect(tester.testTextInput.isVisible, isFalse);
    await _closeSession(tester, app);
  });

  testWidgets('swiping the menu open from the edge and closing it keeps the keyboard hidden', (tester) async {
    final app = await _openSession(tester);
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await _pumpFor(tester, 250);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.dragFrom(const Offset(5, 400), const Offset(320, 0));
    await _pumpFor(tester, 600);
    expect(find.text('Connection & access'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tapAt(const Offset(395, 400));
    await _pumpFor(tester, 600);
    expect(find.text('Connection & access'), findsNothing);
    expect(_composerFocused(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    await _closeSession(tester, app);
  });

  testWidgets('explicitly tapping the composer still opens the keyboard', (tester) async {
    final app = await _openSession(tester);
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await _pumpFor(tester, 250);
    expect(tester.testTextInput.isVisible, isTrue);

    // Menu open + close: keyboard is gone...
    await tester.tap(find.byTooltip('Menu'));
    await _pumpFor(tester, 600);
    await tester.tapAt(const Offset(395, 400));
    await _pumpFor(tester, 600);
    expect(tester.testTextInput.isVisible, isFalse);

    // ...until the user taps the input field again.
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await _pumpFor(tester, 250);
    expect(_composerFocused(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await _closeSession(tester, app);
  });

  testWidgets('closing a bottom sheet from the composer does not pop the keyboard up', (tester) async {
    final app = await _openSession(tester);
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await _pumpFor(tester, 250);
    expect(tester.testTextInput.isVisible, isTrue);

    final shell = find.byKey(const ValueKey('composer-shell'));
    expect(shell, findsOneWidget);
    await tester.tap(shell);
    await _pumpFor(tester, 600);
    expect(find.text('Command approval settings'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);

    // Dismiss the sheet by tapping the barrier above it.
    await tester.tapAt(const Offset(200, 60));
    await _pumpFor(tester, 600);
    expect(find.text('Command approval settings'), findsNothing);
    expect(_composerFocused(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    // Same for the packed actions menu → auto-compact sheet (opened while typing).
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await _pumpFor(tester, 250);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.byKey(const ValueKey('composer-more-actions')));
    await _pumpFor(tester, 600);
    expect(find.byKey(const ValueKey('composer-auto-compact')), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.byKey(const ValueKey('composer-auto-compact')));
    await _pumpFor(tester, 600);
    expect(find.text('Auto-compact'), findsOneWidget);
    await tester.tapAt(const Offset(200, 60));
    await _pumpFor(tester, 600);
    expect(find.text('Auto-compact'), findsNothing);
    expect(_composerFocused(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
    await _closeSession(tester, app);
  });
}
