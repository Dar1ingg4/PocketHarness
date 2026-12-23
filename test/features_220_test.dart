import 'dart:convert';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/chat_prefs.dart';
import 'package:pocket_harness/device_identity.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/quick_phrases.dart';
import 'package:pocket_harness/saved_hosts.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/transcript.dart';
import 'package:pocket_harness/widgets/code_block.dart';
import 'package:pocket_harness/widgets/file_diff.dart';
import 'package:pocket_harness/widgets/queue_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('diffLines', () {
    test('marks removed, added and context lines in order', () {
      final lines = diffLines('a\nb\nc', 'a\nB\nc');
      expect(lines.map((l) => l.op).toList(), [DiffOp.context, DiffOp.remove, DiffOp.add, DiffOp.context]);
      expect(lines[0].text, 'a');
      expect(lines[1].text, 'b');
      expect(lines[2].text, 'B');
      expect(lines[3].text, 'c');
    });

    test('line numbers follow the original offsets', () {
      final lines = diffLines('x', 'x\ny', fromLine: 9, toLine: 9);
      final added = lines.firstWhere((l) => l.op == DiffOp.add);
      expect(added.newNo, 11);
      expect(added.text, 'y');
    });

    test('empty source is a pure addition and back', () {
      expect(diffLines('', 'one\ntwo').every((l) => l.op == DiffOp.add), isTrue);
      expect(diffLines('one\ntwo', '').every((l) => l.op == DiffOp.remove), isTrue);
    });
  });

  group('highlightCode', () {
    test('keeps the source text intact and colours keywords', () {
      final span = highlightCode('if (x) {\n  return 42; // done\n}', 'dart');
      final plain = span.toPlainText();
      expect(plain, 'if (x) {\n  return 42; // done\n}');
      expect(span.children, isNotNull);
      final colours = span.children!.whereType<TextSpan>().map((s) => s.style?.color).toSet();
      expect(colours, contains(CodeColor.keyword));
      expect(colours, contains(CodeColor.comment));
      expect(colours, contains(CodeColor.number));
    });

    test('plain text without language still passes through', () {
      final span = highlightCode('hello world', '');
      expect(span.toPlainText(), 'hello world');
    });
  });

  group('ChatPrefsStore', () {
    test('pin, rename, hide and mute persist independently', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await ChatPrefsStore.setPinned(prefs, 'p1', 's1', true);
      await ChatPrefsStore.rename(prefs, 'p1', 's1', '  My chat  ');
      await ChatPrefsStore.setHidden(prefs, 'p1', 's2', true);
      await ChatPrefsStore.setMuted(prefs, 'p1', 's1', true);

      final all = ChatPrefsStore.all(prefs);
      expect(all[ChatPrefsStore.keyFor('p1', 's1')]!.pinned, isTrue);
      expect(ChatPrefsStore.get(prefs, 'p1', 's1').customTitle, 'My chat');
      expect(ChatPrefsStore.get(prefs, 'p1', 's2').hidden, isTrue);
      expect(ChatPrefsStore.isMuted(prefs, 'p1', 's1'), isTrue);
      expect(ChatPrefsStore.isMuted(prefs, 'p1', 's2'), isFalse);

      // Clearing every flag removes the entry.
      await ChatPrefsStore.setPinned(prefs, 'p1', 's1', false);
      await ChatPrefsStore.rename(prefs, 'p1', 's1', '');
      expect(ChatPrefsStore.all(prefs).containsKey(ChatPrefsStore.keyFor('p1', 's1')), isFalse);

      await ChatPrefsStore.setMuted(prefs, 'p1', 's1', false);
      expect(ChatPrefsStore.isMuted(prefs, 'p1', 's1'), isFalse);
    });
  });

  group('QuickPhraseStore', () {
    test('defaults, add, dedupe, update and remove', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      expect(QuickPhraseStore.load(prefs).map((p) => p.text), contains('Continue'));

      await QuickPhraseStore.add(prefs, 'Ship it');
      await QuickPhraseStore.add(prefs, 'Ship it');
      final list = QuickPhraseStore.load(prefs);
      expect(list.where((p) => p.text == 'Ship it'), hasLength(1));

      final id = list.firstWhere((p) => p.text == 'Ship it').id;
      await QuickPhraseStore.update(prefs, id, 'Ship it now');
      expect(QuickPhraseStore.load(prefs).any((p) => p.text == 'Ship it now'), isTrue);

      await QuickPhraseStore.remove(prefs, id);
      expect(QuickPhraseStore.load(prefs).any((p) => p.id == id), isFalse);
    });
  });

  group('host addresses across Wi-Fi and Tailscale', () {
    test('isTailscaleAddress recognises only 100.64.0.0/10', () {
      expect(isTailscaleAddress('100.64.0.1:8787'), isTrue);
      expect(isTailscaleAddress('100.122.34.95:8787'), isTrue);
      expect(isTailscaleAddress('100.127.255.254'), isTrue);
      expect(isTailscaleAddress('100.63.0.1:8787'), isFalse);
      expect(isTailscaleAddress('100.128.0.1:8787'), isFalse);
      expect(isTailscaleAddress('192.168.1.3:8787'), isFalse);
      expect(isTailscaleAddress('my-pc:8787'), isFalse);
    });

    test('HostAddressBook remembers both addresses per PC and picks by network', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await HostAddressBook.remember(prefs, 'phh_box', '192.168.1.3:8787', 'wifi');
      await HostAddressBook.remember(prefs, 'phh_box', '100.122.34.95:8787', 'mobile');

      final known = HostAddressBook.entries(prefs, 'phh_box');
      expect(known['wifi'], '192.168.1.3:8787');
      expect(known['tailscale'], '100.122.34.95:8787');

      const savedWifi = SavedHost(name: 'Home PC', address: '192.168.1.3:8787', hostId: 'phh_box');
      const savedTails = SavedHost(name: 'Home PC', address: '100.122.34.95:8787', hostId: 'phh_box');
      expect(HostAddressBook.pick(prefs, savedWifi, 'wifi'), '192.168.1.3:8787');
      expect(HostAddressBook.pick(prefs, savedWifi, 'mobile'), '100.122.34.95:8787');
      expect(HostAddressBook.pick(prefs, savedTails, 'wifi'), '192.168.1.3:8787');
      expect(HostAddressBook.pick(prefs, savedTails, 'mobile'), '100.122.34.95:8787');
      // No hostId -> the saved address itself.
      expect(HostAddressBook.pick(prefs, const SavedHost(address: '10.0.0.5:8787'), 'wifi'), '10.0.0.5:8787');
      // Both addresses are probed.
      expect(HostAddressBook.probeAddresses(prefs, savedWifi, 'mobile'),
          containsAll(['100.122.34.95:8787', '192.168.1.3:8787']));

      await HostAddressBook.forget(prefs, 'phh_box');
      expect(HostAddressBook.entries(prefs, 'phh_box'), isEmpty);
    });

    test('SavedHost stores hostId and HostStore.setHostId links the saved address', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final list = await HostStore.add(prefs, const SavedHost(name: 'PC', address: '192.168.1.3:8787'));
      expect(list.single.hostId, '');

      final updated = await HostStore.setHostId(prefs, 'http://192.168.1.3:8787/', 'phh_box');
      expect(updated.single.hostId, 'phh_box');
      expect(HostStore.load(prefs).single.hostId, 'phh_box');

      // Roundtrip through JSON keeps the id.
      expect(SavedHost.fromJson(jsonDecode(jsonEncode(updated.single.toJson())))!.hostId, 'phh_box');
    });

    test('DeviceIdentityStore.resolveWithInfo finds a credential by hostId on another address', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await DeviceIdentityStore.save(
        prefs,
        'http://192.168.1.3:8787',
        deviceId: 'dev_1',
        token: 'phd_wifi_key',
        hostId: 'phh_box',
      );

      final mock = MockClient((req) async {
        if (req.url.path == '/api/auth/info') {
          return http.Response(
            jsonEncode({'ok': true, 'hostname': 'PC', 'hostId': 'phh_box', 'version': '2.2.0', 'passwordSet': true}),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{"error":{"code":"not_found"}}', 404);
      });

      final res = await DeviceIdentityStore.resolveWithInfo(prefs, 'http://100.122.34.95:8787', httpClient: mock);
      expect(res.info?.hostId, 'phh_box');
      expect(res.credential?.token, 'phd_wifi_key');
      expect(res.credential?.deviceId, 'dev_1');

      // Removing by one address forgets every address of the same PC.
      await DeviceIdentityStore.remove(prefs, 'http://100.122.34.95:8787', hostId: 'phh_box');
      expect(DeviceIdentityStore.load(prefs, 'http://192.168.1.3:8787'), isNull);
      expect(DeviceIdentityStore.loadByHostId(prefs, 'phh_box'), isNull);
    });
  });

  group('formatScheduleTime', () {
    final now = DateTime(2026, 12, 23, 12, 0);
    test('today, tomorrow and a later date', () {
      expect(formatScheduleTime(DateTime(2026, 12, 23, 14, 5), now: now), '14:05');
      expect(formatScheduleTime(DateTime(2026, 12, 24, 9, 0), now: now), 'Tomorrow 09:00');
      expect(formatScheduleTime(DateTime(2026, 12, 26, 8, 30), now: now), '26.12 08:30');
    });
  });

  group('transcriptItemText', () {
    test('collects answer text, user text and tool details', () {
      final items = buildTranscriptItems([
        {'id': 'e1', 'kind': 'user', 'text': 'Please fix the login'},
        {
          'id': 'e2',
          'kind': 'assistant',
          'segments': [
            {'type': 'reasoning', 'text': 'thinking hard'},
            {
              'type': 'toolCall',
              'call': {
                'name': 'edit_file',
                'title': 'Edit app.dart',
                'paramsText': '{"path":"lib/app.dart"}',
              },
            },
            {'type': 'text', 'text': 'All done now'},
          ],
        },
      ]);
      final text = items.map(transcriptItemText).join('\n').toLowerCase();
      expect(text, contains('please fix the login'));
      expect(text, contains('thinking hard'));
      expect(text, contains('edit app.dart'));
      expect(text, contains('all done now'));
    });
  });

  group('ScheduledPanel & Composer widgets', () {
    testWidgets('ScheduledPanel lists delayed sends and cancels one', (tester) async {
      ScheduledMessage? cancelled;
      final item = ScheduledMessage(
        id: 'sch_1',
        projectId: 'p1',
        sessionId: 's1',
        text: 'Run the nightly tests',
        sendAt: DateTime(2026, 12, 24, 9, 0).millisecondsSinceEpoch,
      );
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ScheduledPanel(
            items: [item],
            canAct: true,
            onCancel: (m) => cancelled = m,
          ),
        ),
      ));
      expect(find.text('Scheduled · 1'), findsOneWidget);
      expect(find.text('Run the nightly tests'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('scheduled-cancel-sch_1')));
      expect(cancelled?.id, 'sch_1');
    });

    testWidgets('QueuePanel shows reorder arrows for normal items only', (tester) async {
      QueueItem? movedUp;
      QueueItem? movedDown;
      const items = [
        QueueItem(id: 'q1', type: 'userMessage', text: 'First'),
        QueueItem(id: 'q2', type: 'userMessage', text: 'Second'),
        QueueItem(id: 'q3', type: 'userMessage', text: 'Scheduled', scheduledForTimestamp: 123),
      ];
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: QueuePanel(
            items: items,
            expanded: true,
            canAct: true,
            working: true,
            onToggle: () {},
            onMoveUp: (i) => movedUp = i,
            onMoveDown: (i) => movedDown = i,
          ),
        ),
      ));
      // First item's up arrow is disabled: tapping it does nothing.
      await tester.tap(find.byKey(const ValueKey('queue-up-q1')), warnIfMissed: false);
      expect(movedUp, isNull);
      await tester.tap(find.byKey(const ValueKey('queue-down-q1')));
      expect(movedDown?.id, 'q1');
      await tester.tap(find.byKey(const ValueKey('queue-up-q2')));
      expect(movedUp?.id, 'q2');
      // Scheduled items are not reorderable.
      expect(find.byKey(const ValueKey('queue-up-q3')), findsNothing);
      expect(find.byKey(const ValueKey('queue-down-q3')), findsNothing);
    });
  });
}
