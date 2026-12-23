import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/notification_center.dart';
import 'package:pocket_harness/notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake SSE transport: the test writes raw `event:` / `data:` frames into
/// [controller], like the gateway does.
class _FakeSse extends http.BaseClient {
  final StreamController<List<int>> controller = StreamController<List<int>>();
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls++;
    return http.StreamedResponse(controller.stream, 200, headers: {'content-type': 'text/event-stream'});
  }

  void add(String text) {
    if (!controller.isClosed) controller.add(utf8.encode(text));
  }

  @override
  void close() {
    if (!controller.isClosed) controller.close();
    super.close();
  }
}

/// Records every notification / service call instead of touching Android.
class _FakeNotifications extends PhNotifications {
  _FakeNotifications() : super(const MethodChannel('test/notifications'));

  final List<Map<String, dynamic>> shown = [];
  final List<int> cancelled = [];
  int cancelAllCalls = 0;
  bool serviceOn = false;
  bool serviceStartOk = true;
  final List<String> serviceBodies = [];
  int stopServiceCalls = 0;
  final List<Map<String, dynamic>> pending = [];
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
  Future<bool> openSettings() async => true;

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
  }) async {
    shown.add({
      'id': id,
      'title': title,
      'body': body,
      'bigText': bigText,
      'actions': [
        for (final a in actions)
          {'id': a.id, 'label': a.label, 'payload': a.payload, if (a.reply) 'reply': true},
      ],
      'payload': payload,
      'silentUpdate': silentUpdate,
    });
    return true;
  }

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
  }

  @override
  Future<void> cancelAllAlerts() async {
    cancelAllCalls++;
  }

  @override
  Future<bool> startService({required String title, required String body}) async {
    if (!serviceStartOk) return false;
    serviceOn = true;
    serviceBodies.add(body);
    return true;
  }

  @override
  Future<bool> updateService({required String title, required String body}) async {
    if (serviceOn) serviceBodies.add(body);
    return serviceOn;
  }

  @override
  Future<void> stopService() async {
    serviceOn = false;
    stopServiceCalls++;
  }

  @override
  Future<bool> serviceRunning() async => serviceOn;

  @override
  Future<List<Map<String, dynamic>>> consumePending() async {
    final out = List<Map<String, dynamic>>.from(pending);
    pending.clear();
    return out;
  }
}

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> _settle([int rounds = 8]) async {
  for (var i = 0; i < rounds; i++) {
    await pumpEventQueue();
  }
}

String _hello() =>
    'event: hello\ndata: {"protocol":1,"streamId":"st_1","version":"2.0.0","heartbeatMs":20000}\n\n';

String _controlStatus({String sessionId = '', String primary = 'Send', Map<String, dynamic>? pending}) {
  final data = {
    'ok': true,
    'available': true,
    'connected': true,
    'ui': {
      'active': true,
      'composer': {
        'sessionId': sessionId,
        'primaryLabel': primary,
        'editorText': '',
        'model': 'm',
        'reasoning': 'high',
      },
      'pending': pending,
      'tabs': <String>[],
    },
  };
  return 'event: control.status\ndata: ${jsonEncode(data)}\n\n';
}

Map<String, dynamic> _session({
  String id = 's1',
  String title = 'Fix login',
  String status = 'idle',
  int updatedAt = 1000,
  String? headType = 'message/assistant',
  String? preview,
  String? parentSessionId,
}) =>
    {
      'id': id,
      'title': title,
      'status': status,
      'updatedAt': updatedAt,
      'headType': ?headType,
      'preview': ?preview,
      'parentSessionId': ?parentSessionId,
    };

class _Harness {
  _Harness({
    required this.client,
    required this.center,
    required this.notif,
    required this.fakes,
    required this.sessions,
    required this.answerCalls,
    required this.interruptCalls,
  });

  final ApiClient client;
  final NotificationCenter center;
  final _FakeNotifications notif;
  final List<_FakeSse> fakes;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> answerCalls;
  final List<Map<String, dynamic>> interruptCalls;

  void sessionsChanged() => fakes.last.add('event: sessions.changed\ndata: {"projectId":"p1"}\n\n');

  Future<void> close() async {
    center.dispose();
    client.close();
  }
}

Future<_Harness> _harness({List<Map<String, dynamic>>? sessions}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final list = sessions ?? [_session()];
  final fakes = <_FakeSse>[];
  final answerCalls = <Map<String, dynamic>>[];
  final interruptCalls = <Map<String, dynamic>>[];
  final mock = MockClient((req) async {
    final path = req.url.path;
    if (path == '/api/projects') {
      return _json({
        'projects': [
          {
            'id': 'p1',
            'name': 'Proj',
            'projectType': 'regular',
            'sessionCount': list.length,
            'subSessionCount': 0,
            'totalSessions': list.length,
          },
        ],
      });
    }
    if (path == '/api/projects/p1/sessions') {
      return _json({
        'project': {'id': 'p1', 'name': 'Proj'},
        'counts': {'main': list.length, 'transient': 0},
        'sessions': list,
      });
    }
    if (path == '/api/control/answer') {
      answerCalls.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
      return _json({'ok': true});
    }
    if (path == '/api/control/interrupt') {
      interruptCalls.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
      return _json({'ok': true});
    }
    if (path == '/api/events/focus') return _json({'ok': true});
    return _json({
      'error': {'code': 'not_found', 'message': 'nope'},
    }, 404);
  });
  final client = ApiClient(
    baseUrl: 'http://10.0.2.2:8787',
    token: 'tok',
    scopes: const ['view', 'send', 'models', 'approvals'],
    httpClient: mock,
    sseClientFactory: () {
      final f = _FakeSse();
      fakes.add(f);
      return f;
    },
  );
  final notif = _FakeNotifications();
  final center = NotificationCenter(
    client: client,
    prefs: prefs,
    hostname: 'TestPC',
    notifications: notif,
  );
  await center.start();
  center.didChangeAppLifecycleState(AppLifecycleState.resumed);
  await _settle();
  expect(fakes, hasLength(1));
  fakes.first.add(_hello());
  await _settle();
  return _Harness(
    client: client,
    center: center,
    notif: notif,
    fakes: fakes,
    sessions: list,
    answerCalls: answerCalls,
    interruptCalls: interruptCalls,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('diffSessionSnapshots (rules)', () {
    SessionSnap snap({
      String status = 'idle',
      int updatedAt = 1000,
      String headType = 'message/assistant',
    }) =>
        SessionSnap(
          projectId: 'p1',
          sessionId: 's1',
          title: 'Fix login',
          status: status,
          headType: headType,
          updatedAt: updatedAt,
        );

    List<SessionNoticeKind> kinds(SessionSnap a, SessionSnap b) => diffSessionSnapshots(
          {sessionKey('p1', 's1'): a},
          {sessionKey('p1', 's1'): b},
        ).map((t) => t.kind).toList();

    test('idle -> working -> idle (new head) is working then finished', () {
      final idle = snap();
      final working = snap(status: 'working', updatedAt: 2000, headType: 'message/user');
      expect(kinds(idle, working), [SessionNoticeKind.working]);
      final done = snap(status: 'idle', updatedAt: 3000, headType: 'turnSummary');
      expect(kinds(working, done), [SessionNoticeKind.finished]);
    });

    test('error and interrupted heads pick their own alerts', () {
      final working = snap(status: 'working', updatedAt: 2000);
      expect(kinds(working, snap(status: 'idle', updatedAt: 3000, headType: 'error')), [SessionNoticeKind.error]);
      expect(kinds(working, snap(status: 'idle', updatedAt: 3000, headType: 'interrupted')), [SessionNoticeKind.stopped]);
    });

    test('the 15-minute recency flip (nothing changed) is not a finish', () {
      final working = snap(status: 'working', updatedAt: 2000, headType: 'message/user');
      final sameIdle = snap(status: 'idle', updatedAt: 2000, headType: 'message/user');
      expect(kinds(working, sameIdle), isEmpty);
    });

    test('approval transitions: approval -> cleared', () {
      final working = snap(status: 'working', updatedAt: 2000);
      final awaiting = snap(status: 'awaiting_approval', updatedAt: 3000, headType: 'elicitationRequest');
      expect(kinds(working, awaiting), [SessionNoticeKind.approval]);
      expect(kinds(awaiting, snap(status: 'working', updatedAt: 4000)), [SessionNoticeKind.approvalCleared]);
      expect(kinds(awaiting, snap(status: 'idle', updatedAt: 4000)), [SessionNoticeKind.approvalCleared]);
    });

    test('sub-agent sessions are left out of the snapshot', () {
      const project = ProjectInfo(
        id: 'p1',
        name: 'Proj',
        projectType: 'regular',
        sessionCount: 1,
        subSessionCount: 1,
        totalSessions: 2,
      );
      final payload = SessionsPayload(
        projectId: 'p1',
        projectName: 'Proj',
        mainCount: 1,
        transientCount: 1,
        sessions: [
          SessionMeta.fromJson(_session(id: 'main')),
          SessionMeta.fromJson(_session(id: 'sub', parentSessionId: 'main')),
        ],
      );
      final s = buildSessionSnapshot([project], {'p1': payload});
      expect(s.keys, [sessionKey('p1', 'main')]);
    });
  });

  group('NotificationCenter', () {
    test('agent working -> finished in background shows alerts, not in foreground', () async {
      final h = await _harness();
      expect(h.notif.serviceOn, isTrue, reason: 'foreground service starts once the stream is live');
      expect(h.notif.serviceBodies, ['Connected to TestPC']);

      // Foreground: the agent starts and finishes while the user is looking at the app.
      h.sessions[0] = _session(status: 'working', updatedAt: 2000, headType: 'message/user');
      h.sessionsChanged();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();
      expect(h.notif.shown, isEmpty, reason: 'no alerts while the app is on screen');

      h.sessions[0] = _session(status: 'idle', updatedAt: 3000, headType: 'turnSummary', preview: 'Fixed it');
      h.sessionsChanged();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();
      expect(h.notif.shown, isEmpty);

      // Background: the next turn notifies.
      h.center.didChangeAppLifecycleState(AppLifecycleState.paused);
      await _settle();

      h.sessions[0] = _session(status: 'working', updatedAt: 4000, headType: 'message/user');
      h.sessionsChanged();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();
      expect(h.notif.shown, hasLength(1));
      final working = h.notif.shown.last;
      expect(working['title'], 'Agent is working');
      expect(working['body'], 'Fix login');
      final actions = working['actions'] as List;
      expect(actions, hasLength(1));
      expect(actions.first['id'], 'stop');
      expect(actions.first['label'], 'Stop');

      h.sessions[0] = _session(status: 'idle', updatedAt: 5000, headType: 'turnSummary', preview: 'All tests pass');
      h.sessionsChanged();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();
      expect(h.notif.shown, hasLength(2));
      final done = h.notif.shown.last;
      expect(done['title'], 'Agent finished');
      expect(done['body'], 'Fix login');
      expect(done['bigText'], 'Fix login\nAll tests pass');
      expect(done['id'], sessionNotificationId('s1'));

      await h.close();
    });

    test('approval pending -> alert with choice buttons; Approve answers the elicitation', () async {
      final h = await _harness(sessions: [_session(status: 'working', updatedAt: 2000)]);
      h.center.didChangeAppLifecycleState(AppLifecycleState.paused);
      await _settle();

      h.sessions[0] = _session(status: 'awaiting_approval', updatedAt: 3000, headType: 'elicitationRequest');
      h.sessionsChanged();
      h.fakes.last.add(_controlStatus(
        sessionId: 's1',
        primary: 'Interrupt',
        pending: {
          'title': 'Run shell command',
          'description': 'rm -rf build',
          'question': 'Allow this command?',
          'choices': ['Allow', 'Deny'],
        },
      ));
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();

      final alert = h.notif.shown.last;
      expect(alert['title'], 'Approval needed');
      expect(alert['body'], 'Run shell command');
      expect(alert['bigText'], contains('Allow this command?'));
      final actions = (alert['actions'] as List).cast<Map>();
      // The approval choices plus the inline "Reply…" action (RemoteInput).
      expect(actions.map((a) => a['label']), ['Allow', 'Deny', 'Reply…']);
      expect(actions.map((a) => a['id']), ['choice_0', 'choice_1', 'reply']);
      expect(actions.last['reply'], isTrue);
      expect((alert['payload'] as Map)['kind'], 'approval');

      // Press "Allow" in the shade: the action comes back to Dart.
      final handler = h.notif.handler!;
      handler({
        'action': 'choice_0',
        'kind': 'approval',
        'projectId': 'p1',
        'sessionId': 's1',
        'label': 'Allow',
        'notifId': '${alert['id']}',
      });
      await _settle();
      expect(h.answerCalls, [
        {'projectId': 'p1', 'sessionId': 's1', 'label': 'Allow'},
      ]);
      expect(h.notif.cancelled, contains(sessionNotificationId('s1')));

      await h.close();
    });

    test('Stop on a working alert interrupts the session', () async {
      final h = await _harness();
      h.center.didChangeAppLifecycleState(AppLifecycleState.paused);
      await _settle();
      h.sessions[0] = _session(status: 'working', updatedAt: 2000, headType: 'message/user');
      h.sessionsChanged();
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();
      expect(h.notif.shown.single['title'], 'Agent is working');

      h.notif.handler!({
        'action': 'stop',
        'kind': 'working',
        'projectId': 'p1',
        'sessionId': 's1',
        'notifId': '${h.notif.shown.single['id']}',
      });
      await _settle();
      expect(h.interruptCalls, [
        {'projectId': 'p1', 'sessionId': 's1'},
      ]);
      await h.close();
    });

    test('revoked in background: service stops, alerts clear, Disconnected alert shows', () async {
      final h = await _harness();
      h.center.didChangeAppLifecycleState(AppLifecycleState.paused);
      await _settle();
      expect(h.notif.serviceOn, isTrue);

      h.fakes.first.add('event: device.revoked\ndata: {"reason":"revoked"}\n\n');
      await _settle();

      expect(h.notif.serviceOn, isFalse);
      expect(h.notif.stopServiceCalls, 1);
      expect(h.notif.cancelAllCalls, greaterThanOrEqualTo(1));
      final alert = h.notif.shown.last;
      expect(alert['id'], kDisconnectedNotificationId);
      expect(alert['title'], 'Disconnected from TestPC');

      await h.close();
    });

    test('tapping a session alert asks Home to open that session', () async {
      final h = await _harness();
      final opened = <SessionRef>[];
      final sub = h.center.openRequests.listen(opened.add);
      h.notif.handler!({
        'action': 'open',
        'kind': 'finished',
        'projectId': 'p1',
        'sessionId': 's1',
        'notifId': '${sessionNotificationId('s1')}',
      });
      await _settle();
      expect(opened, hasLength(1));
      expect(opened.first.projectId, 'p1');
      expect(opened.first.sessionId, 's1');
      await sub.cancel();
      await h.close();
    });
  });
}
