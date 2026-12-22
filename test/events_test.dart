import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/events.dart';
import 'package:pocket_harness/models.dart';

/// A fake SSE transport: one [StreamedResponse] with a controller the test
/// writes raw `event:`/`data:` frames into.
class _FakeSse extends http.BaseClient {
  _FakeSse({this.status = 200});

  final int status;
  final StreamController<List<int>> controller = StreamController<List<int>>();
  int calls = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    calls++;
    final stream = status == 200 ? controller.stream : const Stream<List<int>>.empty();
    return http.StreamedResponse(stream, status, headers: {'content-type': 'text/event-stream'});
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

Future<void> settle([int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await pumpEventQueue();
  }
}

void main() {
  group('GatewayEvents (SSE client)', () {
    test('hello -> focus POST, then typed events reach their streams', () async {
      final focusCalls = <Map<String, dynamic>>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/api/events/focus') {
          focusCalls.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":{"code":"not_found","message":"nope"}}', 404);
      });
      final api = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'dev-token', httpClient: mock);
      final fakes = <_FakeSse>[];
      final events = GatewayEvents(api, sseClientFactory: () {
        final f = _FakeSse();
        fakes.add(f);
        return f;
      });

      final statuses = <ControlStatus>[];
      final updates = <SessionUpdatedEvent>[];
      final queues = <EventsQueueEvent>[];
      final changed = <String?>[];
      var revokedCount = 0;
      events.controlStatus.listen(statuses.add);
      events.sessionUpdated.listen(updates.add);
      events.queue.listen(queues.add);
      events.sessionsChanged.listen(changed.add);
      events.revoked.listen((_) => revokedCount++);

      events.start();
      await settle();
      expect(fakes.length, 1);
      expect(fakes.first.calls, 1);
      expect(events.state.value, EventsState.live);

      // hello carries the stream id: the client posts its focus (none yet).
      fakes.first.add('event: hello\ndata: {"protocol":1,"streamId":"s_abc","version":"1.9.0","heartbeatMs":20000}\n\n');
      await settle();
      expect(focusCalls, hasLength(1));
      expect(focusCalls.last['streamId'], 's_abc');
      expect(focusCalls.last['projectId'], '');
      expect(focusCalls.last['sessionId'], '');

      // Focusing a session posts it once, and again only when it changes.
      await events.focus('p1', 's1');
      await settle();
      expect(focusCalls, hasLength(2));
      expect(focusCalls.last, {'streamId': 's_abc', 'projectId': 'p1', 'sessionId': 's1'});
      await events.focus('p1', 's1');
      await settle();
      expect(focusCalls, hasLength(2));
      expect(events.isFocusedOn('p1', 's1'), isTrue);

      fakes.first.add('event: control.status\ndata: {"ok":true,"available":true,"connected":true,"ui":{"active":true,"composer":{"sessionId":"s1","primaryLabel":"Interrupt","editorText":"","model":"m","reasoning":""},"pending":null,"tabs":["Chat"]}}\n\n');
      fakes.first.add('event: session.updated\ndata: {"projectId":"p1","sessionId":"s1","headEntryId":"h2","totalEntries":2}\n\n');
      fakes.first.add('event: queue\ndata: {"projectId":"p1","sessionId":"s1","queue":{"ok":true,"items":[{"id":"q1","type":"userMessage","text":"later"}]}}\n\n');
      fakes.first.add('event: sessions.changed\ndata: {"projectId":"p1"}\n\n');
      fakes.first.add(': hb 12345\n\n');
      await settle();
      expect(statuses, hasLength(1));
      expect(statuses.first.available, isTrue);
      expect(statuses.first.composer?.sessionId, 's1');
      expect(statuses.first.composer?.primaryLabel, 'Interrupt');
      expect(updates, hasLength(1));
      expect(updates.first.projectId, 'p1');
      expect(updates.first.sessionId, 's1');
      expect(updates.first.headEntryId, 'h2');
      expect(updates.first.totalEntries, 2);
      expect(queues, hasLength(1));
      expect(queues.first.queue.items.single.text, 'later');
      expect(changed, ['p1']);

      // A frame split across chunks is reassembled.
      fakes.first.add('event: session.upd');
      await settle();
      fakes.first.add('ated\ndata: {"projectId":"p1","sessionId":"s1","headEntryId":"h3","totalEntries":3}\n\n');
      await settle();
      expect(updates, hasLength(2));
      expect(updates.last.headEntryId, 'h3');

      // device.revoked: state flips, listeners fire, no reconnect.
      fakes.first.add('event: device.revoked\ndata: {"reason":"revoked"}\n\n');
      await settle();
      expect(events.state.value, EventsState.revoked);
      expect(revokedCount, 1);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fakes.length, 1, reason: 'no reconnect after a revoke');

      await events.focus('p1', 's2');
      await settle();
      expect(focusCalls, hasLength(2), reason: 'no focus calls after revoke');
      events.dispose();
      fakes.first.close();
    });

    test('an older gateway without /api/events marks the stream unsupported (polling fallback)', () async {
      final mock = MockClient((req) async => http.Response('{"error":{"code":"not_found","message":"Not found"}}', 404));
      final api = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 't', httpClient: mock);
      final fakes = <_FakeSse>[];
      final events = GatewayEvents(api, sseClientFactory: () {
        final f = _FakeSse(status: 404);
        fakes.add(f);
        return f;
      });
      events.start();
      await settle();
      expect(events.state.value, EventsState.unsupported);
      expect(events.isUnsupported, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fakes, hasLength(1), reason: 'no retries when unsupported');
      events.dispose();
    });

    test('401 marks the stream revoked', () async {
      final mock = MockClient((req) async => http.Response('{}', 401));
      final api = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 't', httpClient: mock);
      final events = GatewayEvents(api, sseClientFactory: () => _FakeSse(status: 401));
      var revoked = 0;
      events.revoked.listen((_) => revoked++);
      events.start();
      await settle();
      expect(events.state.value, EventsState.revoked);
      expect(revoked, 1);
      events.dispose();
    });

    test('a dropped stream reconnects and re-sends the focus after the new hello', () async {
      final focusCalls = <Map<String, dynamic>>[];
      final mock = MockClient((req) async {
        if (req.url.path == '/api/events/focus') {
          focusCalls.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":{"code":"not_found","message":"nope"}}', 404);
      });
      final api = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 't', httpClient: mock);
      final fakes = <_FakeSse>[];
      final events = GatewayEvents(api, sseClientFactory: () {
        final f = _FakeSse();
        fakes.add(f);
        return f;
      });
      events.start();
      await settle();
      await events.focus('p1', 's1');
      fakes[0].add('event: hello\ndata: {"protocol":1,"streamId":"s_one"}\n\n');
      await settle();
      expect(focusCalls.last['streamId'], 's_one');

      // The connection drops (server restart, network change).
      await fakes[0].controller.close();
      await settle();
      expect(events.state.value, EventsState.reconnecting);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      await settle();
      expect(fakes.length, 2, reason: 'reconnected with a backoff');

      fakes[1].add('event: hello\ndata: {"protocol":1,"streamId":"s_two"}\n\n');
      await settle();
      expect(focusCalls.last['streamId'], 's_two');
      expect(focusCalls.last['projectId'], 'p1');
      expect(focusCalls.last['sessionId'], 's1');
      expect(events.state.value, EventsState.live);

      events.dispose();
      fakes[1].close();
    });
  });
}
