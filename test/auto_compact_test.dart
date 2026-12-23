import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/auto_compact.dart';
import 'package:pocket_harness/notification_center.dart';
import 'package:pocket_harness/notifications.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/auto_compact_sheet.dart';
import 'package:pocket_harness/widgets/composer.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake SSE transport: the test writes raw `event:` / `data:` frames into
/// [controller], like the gateway does.
class _FakeSse extends http.BaseClient {
  final StreamController<List<int>> controller = StreamController<List<int>>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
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

class _SilentNotifications extends PhNotifications {
  _SilentNotifications() : super(const MethodChannel('test/notifications'));

  @override
  void setActionHandler(void Function(Map<String, dynamic> action)? h) {}

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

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
  }) async =>
      true;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAllAlerts() async {}

  @override
  Future<bool> startService({required String title, required String body}) async => true;

  @override
  Future<bool> updateService({required String title, required String body}) async => true;

  @override
  Future<void> stopService() async {}

  @override
  Future<bool> serviceRunning() async => false;

  @override
  Future<List<Map<String, dynamic>>> consumePending() async => const [];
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

Map<String, dynamic> _session({
  String id = 's1',
  String title = 'Big chat',
  String status = 'idle',
  int updatedAt = 1000,
  int? contextTokens = 1500,
}) =>
    {
      'id': id,
      'title': title,
      'status': status,
      'updatedAt': updatedAt,
      'headType': 'message/assistant',
      'contextTokens': ?contextTokens,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AutoCompactConfig / AutoCompactStore', () {
    test('defaults to off and survives a save/load roundtrip', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const base = 'http://10.0.2.2:8787';

      expect(AutoCompactStore.load(prefs, base, 'p1', 's1'), AutoCompactConfig.disabled);
      expect(AutoCompactStore.all(prefs, base), isEmpty);

      await AutoCompactStore.save(prefs, base, 'p1', 's1', const AutoCompactConfig(enabled: true, threshold: 42000));
      final cfg = AutoCompactStore.load(prefs, '10.0.2.2:8787', 'p1', 's1');
      expect(cfg.enabled, isTrue);
      expect(cfg.threshold, 42000);

      final all = AutoCompactStore.all(prefs, 'http://10.0.2.2:8787/');
      expect(all.keys, [sessionKey('p1', 's1')]);
      expect(all[sessionKey('p1', 's1')]!.threshold, 42000);
      expect(AutoCompactStore.all(prefs, 'http://192.168.1.3:8787'), isEmpty, reason: 'per host');

      await AutoCompactStore.clear(prefs, base, 'p1', 's1');
      expect(AutoCompactStore.load(prefs, base, 'p1', 's1').enabled, isFalse);
      expect(AutoCompactStore.all(prefs, base), isEmpty);
    });

    test('disabled configs stay out of all() and due() only fires at or above the limit', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const base = 'http://10.0.2.2:8787';
      await AutoCompactStore.save(prefs, base, 'p1', 'off', const AutoCompactConfig(enabled: false, threshold: 1000));
      expect(AutoCompactStore.all(prefs, base), isEmpty);

      const cfg = AutoCompactConfig(enabled: true, threshold: 1000);
      expect(AutoCompactStore.due(null, cfg), isFalse);
      expect(AutoCompactStore.due(999, cfg), isFalse);
      expect(AutoCompactStore.due(1000, cfg), isTrue);
      expect(AutoCompactStore.due(1000, AutoCompactConfig.disabled), isFalse);
    });

    test('thresholds outside the allowed range are clamped', () {
      expect(AutoCompactConfig.fromJson({'enabled': true, 'threshold': 5}).threshold, AutoCompactConfig.minThreshold);
      expect(AutoCompactConfig.fromJson({'enabled': true, 'threshold': 999999999}).threshold, AutoCompactConfig.maxThreshold);
    });
  });

  group('NotificationCenter auto-compact', () {
    Future<({ApiClient client, NotificationCenter center, List<_FakeSse> fakes, List<Map<String, dynamic>> slash})> harness({
      required List<Map<String, dynamic>> sessions,
      List<Map<String, dynamic>>? slashResponse,
      bool enable = true,
      int threshold = 1000,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      if (enable) {
        await AutoCompactStore.save(
          prefs,
          'http://10.0.2.2:8787',
          'p1',
          's1',
          AutoCompactConfig(enabled: true, threshold: threshold),
        );
      }
      final fakes = <_FakeSse>[];
      final slash = <Map<String, dynamic>>[];
      var slashOk = true;
      final mock = MockClient((req) async {
        final path = req.url.path;
        if (path == '/api/projects') {
          return _json({
            'projects': [
              {'id': 'p1', 'name': 'Proj', 'projectType': 'regular', 'sessionCount': sessions.length, 'subSessionCount': 0, 'totalSessions': sessions.length},
            ],
          });
        }
        if (path == '/api/projects/p1/sessions') {
          return _json({
            'project': {'id': 'p1', 'name': 'Proj'},
            'counts': {'main': sessions.length, 'transient': 0},
            'sessions': sessions,
          });
        }
        if (path == '/api/control/slash_command') {
          slash.add(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
          if (slashResponse != null) return _json({'ok': false, 'error': 'control_offline'});
          return _json({'ok': slashOk});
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
      final center = NotificationCenter(
        client: client,
        prefs: prefs,
        hostname: 'TestPC',
        notifications: _SilentNotifications(),
      );
      await center.start();
      center.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await _settle();
      fakes.last.add('event: hello\ndata: {"protocol":1,"streamId":"st_1","version":"2.0.0","heartbeatMs":20000}\n\n');
      await _settle();
      return (client: client, center: center, fakes: fakes, slash: slash);
    }

    /// Like the gateway: the session database changed -> sessions.changed.
    Future<void> changed(({ApiClient client, NotificationCenter center, List<_FakeSse> fakes, List<Map<String, dynamic>> slash}) h) async {
      h.fakes.last.add('event: sessions.changed\ndata: {"projectId":"p1"}\n\n');
      await Future<void>.delayed(const Duration(milliseconds: 650));
      await _settle();
    }

    test('sends /compact when the idle context is above the limit, once per overflow', () async {
      final sessions = [_session(contextTokens: 1500)];
      final h = await harness(sessions: sessions);
      // The initial silent snapshot already sees the overflow.
      expect(h.slash, [
        {'projectId': 'p1', 'sessionId': 's1', 'command': 'compact'},
      ]);

      // Another change with the same context does not repeat the command.
      sessions[0] = _session(contextTokens: 1500, updatedAt: 2000);
      await changed(h);
      expect(h.slash, hasLength(1));

      // Context dropped after compaction -> re-armed; a new overflow fires again.
      sessions[0] = _session(contextTokens: 400, updatedAt: 3000);
      await changed(h);
      sessions[0] = _session(contextTokens: 2500, updatedAt: 4000);
      await changed(h);
      expect(h.slash, hasLength(2));

      h.center.dispose();
      h.client.close();
    });

    test('does not compact while the agent is working; fires when the turn is over', () async {
      final sessions = [_session(status: 'working', contextTokens: 5000, updatedAt: 2000)];
      final h = await harness(sessions: sessions);
      await _settle();
      expect(h.slash, isEmpty, reason: 'never interrupt a running turn with /compact');

      sessions[0] = _session(status: 'idle', contextTokens: 5000, updatedAt: 3000);
      await changed(h);
      expect(h.slash, [
        {'projectId': 'p1', 'sessionId': 's1', 'command': 'compact'},
      ]);

      h.center.dispose();
      h.client.close();
    });

    test('disabled sessions never compact', () async {
      final sessions = [_session(contextTokens: 999999)];
      final h = await harness(sessions: sessions, enable: false);
      await _settle();
      expect(h.slash, isEmpty);
      h.center.dispose();
      h.client.close();
    });

    test('a failed /compact attempt is not hammered on every refresh', () async {
      final sessions = [_session(contextTokens: 5000)];
      final h = await harness(sessions: sessions, slashResponse: [
        {'ok': false}
      ]);
      await _settle();
      expect(h.slash, hasLength(1));
      sessions[0] = _session(contextTokens: 5000, updatedAt: 2000);
      await changed(h);
      expect(h.slash, hasLength(1), reason: 'retry waits for the 60 s cooldown');
      h.center.dispose();
      h.client.close();
    });
  });

  group('AutoCompactSheet', () {
    testWidgets('switch + token limit pop the new config', (tester) async {
      AutoCompactConfig? result;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<AutoCompactConfig>(
                  context: ctx,
                  backgroundColor: BColor.panel,
                  isScrollControlled: true,
                  builder: (_) => const AutoCompactSheet(
                    config: AutoCompactConfig.disabled,
                    currentTokens: 42000,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Auto-compact'), findsOneWidget);
      expect(find.text('Auto-compact for this session'), findsOneWidget);
      expect(find.text('Context limit (tokens)'), findsOneWidget);
      expect(find.textContaining('Now: 42.0K tokens'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('auto-compact-switch')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('auto-compact-threshold')), '64000');
      await tester.tap(find.byKey(const ValueKey('auto-compact-save')));
      await tester.pumpAndSettle();

      expect(result, const AutoCompactConfig(enabled: true, threshold: 64000));
    });

    testWidgets('a too small threshold shows an error and does not pop', (tester) async {
      AutoCompactConfig? result;
      var popped = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<AutoCompactConfig>(
                  context: ctx,
                  backgroundColor: BColor.panel,
                  isScrollControlled: true,
                  builder: (_) => const AutoCompactSheet(config: AutoCompactConfig.disabled),
                );
                popped = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('auto-compact-switch')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('auto-compact-threshold')), '50');
      await tester.tap(find.byKey(const ValueKey('auto-compact-save')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Enter'), findsOneWidget);
      expect(popped, isFalse);
      expect(result, isNull);
    });
  });

  group('ComposerBar actions menu', () {
    testWidgets('packs paste image, auto-compact and send later into one expanding button', (tester) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      var pasteTaps = 0;
      var autoTaps = 0;
      var laterTaps = 0;
      var shellTaps = 0;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ComposerBar(
            controller: controller,
            focusNode: focus,
            hasText: true,
            working: false,
            busy: false,
            enabled: true,
            modelLabel: 'model',
            reasoningLabel: 'high',
            hint: 'Ask',
            onChanged: (_) {},
            onSend: () {},
            onStop: () {},
            onModelTap: () {},
            shellMode: 'autoReview',
            onShellTap: () => shellTaps++,
            autoCompact: const AutoCompactConfig(enabled: true, threshold: 100000),
            onAutoCompactTap: () => autoTaps++,
            onPasteImage: () => pasteTaps++,
            onSendLaterTap: () => laterTaps++,
          ),
        ),
      ));
      final more = find.byKey(const ValueKey('composer-more-actions'));
      final shell = find.byKey(const ValueKey('composer-shell'));
      expect(more, findsOneWidget);
      expect(shell, findsOneWidget);
      expect(
        tester.getCenter(more).dx,
        lessThan(tester.getCenter(shell).dx),
        reason: 'the menu button sits where auto-compact used to be: left of shell mode',
      );
      // Collapsed: the packed buttons no longer take space in the row.
      expect(find.byKey(const ValueKey('composer-paste-image')), findsNothing);
      expect(find.byKey(const ValueKey('composer-auto-compact')), findsNothing);
      expect(find.byKey(const ValueKey('composer-send-later')), findsNothing);

      // Expanding shows the very same buttons (same keys, icons and tooltips).
      await tester.tap(more);
      await tester.pumpAndSettle();
      final paste = find.byKey(const ValueKey('composer-paste-image'));
      final auto = find.byKey(const ValueKey('composer-auto-compact'));
      final later = find.byKey(const ValueKey('composer-send-later'));
      expect(paste, findsOneWidget);
      expect(auto, findsOneWidget);
      expect(later, findsOneWidget);
      expect(find.byTooltip('Paste image from clipboard'), findsOneWidget);
      expect(find.byTooltip('Auto-compact: on at 100.0K tokens'), findsOneWidget);
      expect(find.byTooltip('Send later'), findsOneWidget);
      expect(find.byIcon(Icons.content_paste_rounded), findsOneWidget);
      expect(find.byIcon(Icons.compress_rounded), findsOneWidget);
      expect(find.byIcon(Icons.schedule_send_rounded), findsOneWidget);

      await tester.tap(auto);
      await tester.pumpAndSettle();
      expect(autoTaps, 1);

      await tester.tap(more);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('composer-paste-image')));
      await tester.pumpAndSettle();
      expect(pasteTaps, 1);

      await tester.tap(more);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('composer-send-later')));
      await tester.pumpAndSettle();
      expect(laterTaps, 1);

      await tester.tap(shell);
      expect(shellTaps, 1);
      controller.dispose();
      focus.dispose();
    });

    testWidgets('hidden when there are no actions (harness without slash commands)', (tester) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ComposerBar(
            controller: controller,
            focusNode: focus,
            hasText: false,
            working: false,
            busy: false,
            enabled: true,
            modelLabel: 'model',
            reasoningLabel: 'high',
            hint: 'Ask',
            onChanged: (_) {},
            onSend: () {},
            onStop: () {},
            onModelTap: () {},
            shellMode: 'autoReview',
            onShellTap: () {},
          ),
        ),
      ));
      expect(find.byKey(const ValueKey('composer-more-actions')), findsNothing);
      expect(find.byKey(const ValueKey('composer-auto-compact')), findsNothing);
      expect(find.byKey(const ValueKey('composer-shell')), findsOneWidget);
      controller.dispose();
      focus.dispose();
    });
  });
}
