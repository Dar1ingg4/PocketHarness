import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/auto_compact.dart';
import 'package:pocket_harness/chat_prefs.dart';
import 'package:pocket_harness/control_text.dart';
import 'package:pocket_harness/drafts.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/screens/home_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';
const _kToken = 'phd_device_token';

const _kAllCaps = [
  'send',
  'interrupt',
  'models',
  'newChat',
  'open',
  'queue',
  'slashCommands',
  'attachments',
  'shellMode',
  'files',
  'moveSession',
  'createProject',
];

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

/// Stateful fake gateway: moving a chat really changes the session list and
/// creating a project adds it to `/api/projects`.
class _Gateway {
  _Gateway({List<String>? capabilities}) : capabilities = capabilities ?? List.of(_kAllCaps);

  final List<String> capabilities;
  final List<Map<String, dynamic>> projects = [
    {'id': 'p1', 'name': 'No Project', 'projectType': 'regular'},
    {'id': 'p2', 'name': 'Work', 'projectType': 'regular'},
  ];
  final Map<String, List<Map<String, dynamic>>> sessions = {
    'p1': [
      {'id': 's1', 'title': 'Fix the bridge', 'updatedAt': 1700000000000},
    ],
    'p2': [],
  };
  final List<Map<String, dynamic>> controlCalls = [];
  bool failCreate = false;
  bool retainSource = false;
  int _projectSeq = 0;

  Map<String, dynamic> _projectJson(Map<String, dynamic> p) {
    final list = sessions[p['id']] ?? const <Map<String, dynamic>>[];
    return {
      ...p,
      'sessionCount': list.length,
      'subSessionCount': 0,
      'totalSessions': list.length,
    };
  }

  Future<http.Response> _handle(http.Request req) async {
    final path = req.url.path;
    if (path == '/api/auth/me') {
      return _json({
        'ok': true,
        'deviceId': 'dev_1',
        'name': 'Phone',
        'scopes': ['view', 'send', 'models', 'userFiles', 'hostFiles'],
        'isMaster': false,
        'remembered': true,
      });
    }
    if (path == '/api/health') {
      return _json({
        'ok': true,
        'hostname': 'TestPC',
        'version': '2.4.0',
        'projects': projects.length,
        'harness': {'id': 'bionic', 'name': 'Bionic', 'capabilities': capabilities},
      });
    }
    if (path == '/api/control/status') {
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
    }
    if (path == '/api/projects') {
      return _json({'projects': projects.map(_projectJson).toList()});
    }
    final seg = req.url.pathSegments;
    if (seg.length == 4 && seg[0] == 'api' && seg[1] == 'projects' && seg[3] == 'sessions') {
      final pid = seg[2];
      final name = projects.where((p) => p['id'] == pid).map((p) => p['name']).firstOrNull ?? 'Project';
      final list = sessions[pid] ?? const <Map<String, dynamic>>[];
      return _json({
        'project': {'id': pid, 'name': name},
        'counts': {'main': list.length, 'transient': 0},
        'sessions': list,
      });
    }
    if (path == '/api/events/focus') return _json({'ok': true});
    if (req.method == 'POST' && path == '/api/control/move_session') {
      final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
      controlCalls.add({'action': 'move_session', ...body});
      final from = body['projectId'] as String;
      final to = body['targetProjectId'] as String;
      final sid = body['sessionId'] as String;
      final source = sessions[from] ?? [];
      final i = source.indexWhere((s) => s['id'] == sid);
      if (i < 0) return _json({'ok': false, 'error': 'session_not_found'});
      final original = source[i];
      final item = Map<String, dynamic>.from(original);
      if (!retainSource) source.removeAt(i);
      final newId = 'moved-${item['id']}';
      item['id'] = newId;
      sessions.putIfAbsent(to, () => []).add(item);
      return _json({
        'ok': true,
        'moved': true,
        'sessionId': newId,
        'sourceProjectId': from,
        'targetProjectId': to,
        'sourceRetained': retainSource,
        'verified': true,
      });
    }
    if (req.method == 'POST' && path == '/api/control/create_project') {
      final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
      controlCalls.add({'action': 'create_project', ...body});
      if (failCreate) {
        return _json({
          'ok': false,
          'error': 'create_project_failed',
          'detail': 'The folder C:\\Nope does not exist.',
        });
      }
      final name = (body['name'] as String? ?? '').trim();
      final id = 'p-new-${++_projectSeq}';
      projects.add({'id': id, 'name': name, 'projectType': 'regular'});
      sessions[id] = [];
      return _json({
        'ok': true,
        'project': {
          'id': id,
          'name': name,
          'projectType': 'regular',
          'sessionCount': 0,
          'subSessionCount': 0,
          'totalSessions': 0,
        },
      });
    }
    return _json({
      'error': {'code': 'not_found', 'message': 'nope'},
    }, 404);
  }

  http.Client client() => MockClient(_handle);
}

Map<String, Object> _prefs() => {
      'app_role_v1': 'user',
      'bridge_url': _kBase,
      'bridge_token': _kToken,
      'bridge_hostname': 'TestPC',
      'update_checked_at': DateTime.now().millisecondsSinceEpoch,
    };

Future<void> _settle(WidgetTester tester, [int frames = 8, int ms = 50]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<({ApiClient client, _SilentSse sse})> _pumpHome(WidgetTester tester, _Gateway gw, SharedPreferences prefs) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final sse = _SilentSse();
  final client = ApiClient(
    baseUrl: _kBase,
    token: _kToken,
    scopes: const ['view', 'send', 'models', 'userFiles', 'hostFiles'],
    httpClient: gw.client(),
    sseClientFactory: () => sse,
  );
  await tester.pumpWidget(MaterialApp(
    theme: buildAppTheme(),
    home: HomeScreen(client: client, prefs: prefs, hostname: 'TestPC'),
  ));
  await _settle(tester, 12);
  return (client: client, sse: sse);
}

Future<void> _teardown(WidgetTester tester, ApiClient client, _SilentSse sse) async {
  await tester.pumpWidget(const SizedBox());
  client.close();
  if (!sse.controller.isClosed) await sse.controller.close();
  await tester.pump();
}

void main() {
  group('ControlResult parsing for move / create project', () {
    test('move_session result carries the new session id and sourceRetained', () {
      final r = ControlResult.fromJson({
        'ok': true,
        'moved': true,
        'sessionId': 's-new',
        'sourceRetained': true,
      });
      expect(r.ok, isTrue);
      expect(r.moved, isTrue);
      expect(r.sessionId, 's-new');
      expect(r.sourceRetained, isTrue);
      expect(r.project, isNull);
    });

    test('create_project result parses the project and error detail', () {
      final ok = ControlResult.fromJson({
        'ok': true,
        'project': {
          'id': 'p9',
          'name': 'Research',
          'projectType': 'regular',
          'shortIdentifier': 'abcd1234',
        },
      });
      expect(ok.ok, isTrue);
      expect(ok.project?.id, 'p9');
      expect(ok.project?.name, 'Research');

      final err = ControlResult.fromJson({
        'ok': false,
        'error': 'create_project_failed',
        'detail': 'The folder does not exist.',
      });
      expect(err.ok, isFalse);
      expect(err.error, 'create_project_failed');
      expect(err.detail, 'The folder does not exist.');
    });

    test('controlErrorText covers the new move / project codes', () {
      expect(controlErrorText('same_project'), 'The chat is already in this project.');
      expect(controlErrorText('move_failed'), 'Could not move the chat. Try again.');
      expect(controlErrorText('destination_not_found'), contains('destination project'));
      expect(controlErrorText('session_not_found'), contains('not found on the PC'));
      expect(controlErrorText('create_project_failed'), 'Could not create the project.');
      expect(controlErrorText('name_required'), 'Enter a project name.');
      expect(controlErrorText('project_name_too_long'), contains('too long'));
      expect(controlErrorText('move_timeout'), contains('did not respond in time'));
      expect(controlErrorText('rpc_unavailable'), 'Remote control is not available.');
    });
  });

  group('Phone-side prefs migrate with a moved chat', () {
    test('pin, title, mute, draft and auto-compact move to the new session id', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await ChatPrefsStore.setPinned(prefs, 'p1', 's1', true);
      await ChatPrefsStore.rename(prefs, 'p1', 's1', 'My chat');
      await ChatPrefsStore.setMuted(prefs, 'p1', 's1', true);
      await DraftStore.save(prefs, _kBase, 'p1', 's1', 'half-written task');
      await AutoCompactStore.save(
        prefs,
        _kBase,
        'p1',
        's1',
        const AutoCompactConfig(enabled: true, threshold: 120000),
      );

      await ChatPrefsStore.move(prefs,
          fromProjectId: 'p1', fromSessionId: 's1', toProjectId: 'p2', toSessionId: 's2');
      await DraftStore.move(prefs, _kBase,
          fromProjectId: 'p1', fromSessionId: 's1', toProjectId: 'p2', toSessionId: 's2');
      await AutoCompactStore.move(prefs, _kBase,
          fromProjectId: 'p1', fromSessionId: 's1', toProjectId: 'p2', toSessionId: 's2');

      expect(ChatPrefsStore.get(prefs, 'p1', 's1').pinned, isFalse);
      final moved = ChatPrefsStore.get(prefs, 'p2', 's2');
      expect(moved.pinned, isTrue);
      expect(moved.customTitle, 'My chat');
      expect(ChatPrefsStore.mutedKeys(prefs), contains(ChatPrefsStore.keyFor('p2', 's2')));
      expect(ChatPrefsStore.mutedKeys(prefs), isNot(contains(ChatPrefsStore.keyFor('p1', 's1'))));

      expect(DraftStore.load(prefs, _kBase, 'p1', 's1'), isEmpty);
      expect(DraftStore.load(prefs, _kBase, 'p2', 's2'), 'half-written task');

      expect(AutoCompactStore.load(prefs, _kBase, 'p1', 's1'), AutoCompactConfig.disabled);
      expect(AutoCompactStore.load(prefs, _kBase, 'p2', 's2'),
          const AutoCompactConfig(enabled: true, threshold: 120000));
    });

    test('move keeps an existing destination value instead of overwriting it', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await ChatPrefsStore.setPinned(prefs, 'p1', 's1', true);
      await ChatPrefsStore.rename(prefs, 'p1', 's1', 'Source title');
      await ChatPrefsStore.rename(prefs, 'p2', 's2', 'Dest title');
      await ChatPrefsStore.setMuted(prefs, 'p1', 's1', true);
      await DraftStore.save(prefs, _kBase, 'p1', 's1', 'old');
      await DraftStore.save(prefs, _kBase, 'p2', 's2', 'new');

      await ChatPrefsStore.move(prefs,
          fromProjectId: 'p1', fromSessionId: 's1', toProjectId: 'p2', toSessionId: 's2');
      await DraftStore.move(prefs, _kBase,
          fromProjectId: 'p1', fromSessionId: 's1', toProjectId: 'p2', toSessionId: 's2');

      expect(ChatPrefsStore.get(prefs, 'p1', 's1').pinned, isFalse);
      expect(ChatPrefsStore.get(prefs, 'p1', 's1').customTitle, isEmpty);
      final dest = ChatPrefsStore.get(prefs, 'p2', 's2');
      expect(dest.pinned, isFalse);
      expect(dest.customTitle, 'Dest title', reason: 'an existing destination pref is not overwritten');
      expect(ChatPrefsStore.mutedKeys(prefs), contains(ChatPrefsStore.keyFor('p2', 's2')));
      expect(DraftStore.load(prefs, _kBase, 'p2', 's2'), 'new');
      expect(DraftStore.load(prefs, _kBase, 'p1', 's1'), isEmpty);
    });
  });

  group('HomeScreen: Move chat to project', () {
    testWidgets('swipe → Move → project moves the chat under its new session id', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      await ChatPrefsStore.setPinned(prefs, 'p1', 's1', true);
      await DraftStore.save(prefs, _kBase, 'p1', 's1', 'still typing');
      final gw = _Gateway();
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);
      expect(find.text('Fix the bridge'), findsOneWidget);
      expect(find.byKey(const ValueKey('new-project-button')), findsOneWidget);

      // Swipe the chat left: the action sheet shows Rename / Move / Pin / Remove.
      await tester.drag(find.byKey(const ValueKey('chat-swipe-p1-s1')), const Offset(-500, 0));
      await _settle(tester, 10, 60);
      expect(find.byKey(const ValueKey('chat-action-move')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('chat-action-move')));
      await _settle(tester, 8, 60);

      // Move sheet lists the other project, never the current one.
      expect(find.text('Move to project'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-target-p1')), findsNothing);
      expect(find.byKey(const ValueKey('move-target-p2')), findsOneWidget);
      expect(find.byKey(const ValueKey('move-new-project')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('move-target-p2')));
      await _settle(tester, 12, 80);

      expect(gw.controlCalls, [
        {'action': 'move_session', 'projectId': 'p1', 'sessionId': 's1', 'targetProjectId': 'p2'},
      ]);
      expect(find.text('Moved to “Work”'), findsOneWidget);
      // The old chat is gone from "No Project" and the new row is under Work.
      expect(find.byKey(const ValueKey('chat-swipe-p1-s1')), findsNothing);
      expect(find.byKey(const ValueKey('chat-swipe-p2-moved-s1')), findsNothing,
          reason: 'chats in named projects are shown in the project section');
      expect(find.text('Fix the bridge'), findsOneWidget);

      // Phone-side prefs followed the chat to its new key.
      final movedKey = ChatPrefsStore.keyFor('p2', 'moved-s1');
      expect(ChatPrefsStore.get(prefs, 'p2', 'moved-s1').pinned, isTrue);
      expect(ChatPrefsStore.get(prefs, 'p1', 's1').pinned, isFalse);
      expect(DraftStore.load(prefs, _kBase, 'p2', 'moved-s1'), 'still typing');
      expect(DraftStore.load(prefs, _kBase, 'p1', 's1'), isEmpty);
      expect(movedKey, contains('moved-s1'));

      await _teardown(tester, client, sse);
    });

    testWidgets('sourceRetained shows the soft warning in the snackbar', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      final gw = _Gateway()..retainSource = true;
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);
      expect(find.text('Fix the bridge'), findsOneWidget);

      await tester.drag(find.byKey(const ValueKey('chat-swipe-p1-s1')), const Offset(-500, 0));
      await _settle(tester, 10, 60);
      await tester.tap(find.byKey(const ValueKey('chat-action-move')));
      await _settle(tester, 8, 60);
      await tester.tap(find.byKey(const ValueKey('move-target-p2')));
      await _settle(tester, 12, 80);
      expect(
        find.text('Moved to “Work”, but the original chat stayed in “No Project”'),
        findsOneWidget,
      );
      // Both the original chat and the copy are still visible.
      expect(find.text('Fix the bridge'), findsNWidgets(2));

      await _teardown(tester, client, sse);
    });

    testWidgets('move is hidden when the harness has no moveSession capability', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      final gw = _Gateway(capabilities: const ['send', 'interrupt', 'models', 'newChat']);
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);
      expect(find.byKey(const ValueKey('new-project-button')), findsNothing);

      await tester.drag(find.byKey(const ValueKey('chat-swipe-p1-s1')), const Offset(-500, 0));
      await _settle(tester, 10, 60);
      expect(find.text('Rename chat'), findsOneWidget);
      expect(find.byKey(const ValueKey('chat-action-move')), findsNothing);
      expect(find.text('Move to project…'), findsNothing);

      await tester.tapAt(const Offset(20, 20));
      await _settle(tester, 6, 60);
      await _teardown(tester, client, sse);
    });

    testWidgets('move error is shown in a snackbar and the chat stays put', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      final gw = _Gateway();
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);

      await tester.drag(find.byKey(const ValueKey('chat-swipe-p1-s1')), const Offset(-500, 0));
      await _settle(tester, 10, 60);
      await tester.tap(find.byKey(const ValueKey('chat-action-move')));
      await _settle(tester, 8, 60);
      // Remove the session on the "PC" so move_session fails.
      gw.sessions['p1']!.clear();
      await tester.tap(find.byKey(const ValueKey('move-target-p2')));
      await _settle(tester, 12, 80);
      expect(find.text('The chat was not found on the PC. Refresh the list.'), findsOneWidget);

      await _teardown(tester, client, sse);
    });
  });

  group('HomeScreen: create project', () {
    testWidgets('header button opens the dialog, validates the name and creates a project', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      final gw = _Gateway();
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);

      await tester.tap(find.byKey(const ValueKey('new-project-button')));
      await _settle(tester, 8, 60);
      expect(find.text('New project'), findsOneWidget);
      expect(find.byKey(const ValueKey('new-project-name')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('new-project-create')));
      await _settle(tester, 4, 60);
      expect(find.text('Enter a project name.'), findsOneWidget);
      expect(gw.controlCalls, isEmpty);

      await tester.enterText(find.byKey(const ValueKey('new-project-name')), 'Research');
      await tester.tap(find.byKey(const ValueKey('new-project-create')));
      await _settle(tester, 14, 80);

      expect(gw.controlCalls, [
        {'action': 'create_project', 'name': 'Research'},
      ]);
      expect(find.text('Project “Research” created'), findsOneWidget);
      expect(find.text('New project'), findsNothing);
      expect(find.text('Research'), findsOneWidget);

      await _teardown(tester, client, sse);
    });

    testWidgets('working directory is sent and backend detail is shown in the dialog', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      final gw = _Gateway()..failCreate = true;
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);

      await tester.tap(find.byKey(const ValueKey('new-project-button')));
      await _settle(tester, 8, 60);
      await tester.enterText(find.byKey(const ValueKey('new-project-name')), 'Bad');
      await tester.enterText(find.byKey(const ValueKey('new-project-dir')), r'C:\Nope');
      await tester.tap(find.byKey(const ValueKey('new-project-create')));
      await _settle(tester, 12, 80);

      expect(gw.controlCalls, [
        {'action': 'create_project', 'name': 'Bad', 'workingDirectory': r'C:\Nope'},
      ]);
      // The dialog stays open with the harness explanation instead of a snackbar.
      expect(find.text('The folder C:\\Nope does not exist.'), findsOneWidget);
      expect(find.byKey(const ValueKey('new-project-name')), findsOneWidget);
      expect(find.text('Bad'), findsOneWidget, reason: 'no project row was added');

      await tester.tap(find.text('Cancel'));
      await _settle(tester, 8, 60);
      expect(find.byKey(const ValueKey('new-project-name')), findsNothing);
      await _teardown(tester, client, sse);
    });

    testWidgets('New project… in the move sheet creates the project and moves the chat into it', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs());
      final prefs = await SharedPreferences.getInstance();
      final gw = _Gateway();
      final (:client, :sse) = await _pumpHome(tester, gw, prefs);

      await tester.drag(find.byKey(const ValueKey('chat-swipe-p1-s1')), const Offset(-500, 0));
      await _settle(tester, 10, 60);
      await tester.tap(find.byKey(const ValueKey('chat-action-move')));
      await _settle(tester, 8, 60);
      await tester.tap(find.byKey(const ValueKey('move-new-project')));
      await _settle(tester, 8, 60);
      expect(find.byKey(const ValueKey('new-project-name')), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('new-project-name')), 'Archive');
      await tester.tap(find.byKey(const ValueKey('new-project-create')));
      await _settle(tester, 18, 80);

      expect(gw.controlCalls, [
        {'action': 'create_project', 'name': 'Archive'},
        {'action': 'move_session', 'projectId': 'p1', 'sessionId': 's1', 'targetProjectId': 'p-new-1'},
      ]);
      expect(find.text('Project “Archive” created'), findsNothing,
          reason: 'the chain announces only the move');
      expect(find.text('Moved to “Archive”'), findsOneWidget);
      expect(find.text('Fix the bridge'), findsOneWidget);

      await _teardown(tester, client, sse);
    });
  });
}
