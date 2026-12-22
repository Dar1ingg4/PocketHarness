import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/transcript.dart';
import 'package:pocket_harness/widgets/block_view.dart';

Map<String, dynamic> _reasoning(String id, String text) => {
      'kind': 'assistant',
      'id': id,
      'segments': [
        {'type': 'reasoning', 'text': text},
      ],
    };

Map<String, dynamic> _toolCall(String id, String callId, String name, {String title = 'Run tool', Map<String, dynamic>? result, String params = ''}) => {
      'kind': 'assistant',
      'id': id,
      'segments': [
        {
          'type': 'toolCall',
          'call': {'id': callId, 'name': name, 'title': title, 'paramsText': params, 'result': result},
        },
      ],
    };

Map<String, dynamic> _text(String id, String text) => {
      'kind': 'assistant',
      'id': id,
      'segments': [
        {'type': 'text', 'text': text},
      ],
    };

Map<String, dynamic> _user(String id, String text) => {'kind': 'user', 'id': id, 'text': text, 'chips': [], 'images': []};

Map<String, dynamic> _summary(String id, int ms) => {'kind': 'turnSummary', 'id': id, 'durationMs': ms};

void main() {
  group('transcript grouping (Bionic-like work trace)', () {
    test('folds reasoning and tool calls between text answers into one group', () {
      final blocks = [
        _user('u1', 'fix the bug'),
        {
          'kind': 'assistant',
          'id': 'a1',
          'segments': [
            {'type': 'reasoning', 'text': 'let me look'},
            {'type': 'toolCall', 'call': {'id': 'c1', 'name': 'read_file_lines', 'title': 'Read 40 lines in main.dart', 'paramsText': '{"path":"main.dart"}'}},
          ],
        },
        _toolCall('a2', 'c2', 'edit_file_tool', title: 'Edit main.dart', result: {'fileChanged': {'path': 'main.dart', 'added': 2, 'removed': 1}}),
        {
          'kind': 'assistant',
          'id': 'a3',
          'segments': [
            {'type': 'reasoning', 'text': 'now answer'},
            {'type': 'text', 'text': 'Fixed it.'},
          ],
        },
        _summary('ts1', 16121),
        _user('u2', 'thanks'),
        _text('a4', 'You are welcome.'),
        _summary('ts2', 1200),
      ];
      final items = buildTranscriptItems(blocks);
      expect(items.map((e) => e.runtimeType).toList(), [
        UserItem,
        WorkGroupItem,
        TextItem,
        UserItem,
        TextItem,
        TurnSummaryItem,
      ]);

      final g = items[1] as WorkGroupItem;
      expect(g.key, 'w:r:a1:0');
      expect(g.entries.map((e) => e.kind).toList(), [
        WorkEntryKind.reasoning,
        WorkEntryKind.toolCall,
        WorkEntryKind.toolCall,
        WorkEntryKind.reasoning,
      ]);
      // 2 tools, 1 read file, 1 edited file
      expect(g.counts.tools, 2);
      expect(g.counts.readFiles, 1);
      expect(g.counts.editedFiles, 1);
      expect(workCountsLabel(g.counts), 'Called 2 tools, read 1 file, edited 1 file');
      // turnSummary turned the label into "Worked for ..."
      expect(g.durationMs, 16121);
      expect(workGroupLabel(g), 'Worked for 16s');

      expect((items[2] as TextItem).text, 'Fixed it.');
      // A text-only turn has no work group: just the small summary line.
      final ts = items[5] as TurnSummaryItem;
      expect(ts.durationMs, 1200);
    });

    test('a live group (no turnSummary yet) is labelled with the tool counts', () {
      final items = buildTranscriptItems([
        _user('u1', 'go'),
        _reasoning('a1', 'thinking'),
        _toolCall('a2', 'c1', 'read_file_chars', params: '{"path":"lib/api.dart"}'),
        _toolCall('a3', 'c2', 'read_file_lines', params: '{"path":"lib/api.dart"}'),
        _toolCall('a4', 'c3', 'web_search', title: 'Search web'),
      ]);
      expect(items.length, 2);
      final g = items[1] as WorkGroupItem;
      expect(g.durationMs, isNull);
      expect(workGroupLabel(g), 'Called 3 tools, read 1 file');
      expect(g.counts.tools, 3);
    });

    test('standalone tool results dedupe by call id; reasoning-only group says Worked', () {
      final items = buildTranscriptItems([
        _user('u1', 'x'),
        _toolCall('a1', 'c1', 'read_file_lines', params: '{"path":"a.txt"}'),
        {
          'kind': 'toolResult',
          'id': 't1',
          'call': {'id': 'c1', 'name': 'read_file_lines', 'title': 'Read a.txt', 'paramsText': '{"path":"a.txt"}', 'result': {'text': 'hi'}},
        },
        {
          'kind': 'toolResult',
          'id': 't2',
          'call': {'id': 'c9', 'name': 'shell_command', 'title': 'Run ls', 'paramsText': '', 'result': {'text': 'out'}},
        },
      ]);
      final g = items[1] as WorkGroupItem;
      expect(g.counts.tools, 2);
      expect(g.counts.readFiles, 1);
      expect(g.entries.length, 3);

      final onlyReasoning = buildTranscriptItems([_user('u2', 'y'), _reasoning('a2', 'hmm')]);
      final g2 = onlyReasoning[1] as WorkGroupItem;
      expect(workGroupLabel(g2), 'Worked');
    });

    test('errors, interrupts, approvals and slash commands stay outside groups', () {
      final items = buildTranscriptItems([
        _user('u1', 'go'),
        _reasoning('a1', 'thinking'),
        {'kind': 'error', 'id': 'e1', 'message': 'boom'},
        _toolCall('a2', 'c1', 'shell_command', title: 'Run rm'),
        {'kind': 'elicitation', 'id': 'el1', 'title': 'Approve?', 'steps': []},
        {'kind': 'interrupted', 'id': 'i1'},
        {'kind': 'slashCommand', 'id': 's1', 'text': '/compact'},
        _text('a3', 'done'),
        _summary('ts1', 5000),
      ]);
      expect(items.map((e) => e.runtimeType).toList(), [
        UserItem,
        WorkGroupItem,
        BlockItem,
        WorkGroupItem,
        BlockItem,
        BlockItem,
        BlockItem,
        TextItem,
      ]);
      // Both groups of the turn receive the turn duration.
      expect((items[1] as WorkGroupItem).durationMs, 5000);
      expect((items[3] as WorkGroupItem).durationMs, 5000);
    });

    test('sub-session cards fold into the work group, entry keys stay stable when blocks append', () {
      final base = <Map<String, dynamic>>[
        _user('u1', 'go'),
        _reasoning('a1', 'first'),
        {'kind': 'subSessionRef', 'id': 'ss1', 'sessionId': 'sub-1', 'title': 'Subtask'},
        _toolCall('a2', 'c1', 'shell_command', title: 'Run ls'),
      ];
      final before = buildTranscriptItems(base);
      final g = before[1] as WorkGroupItem;
      expect(g.entries.any((e) => e.kind == WorkEntryKind.subSession), isTrue);
      final keysBefore = g.entries.map((e) => e.key).toList();
      expect(keysBefore, ['r:a1:0', 's:ss1', 'c:a2:0']);

      // The agent appends more work and a text answer: the same group key and
      // entry keys remain, so the screen keeps its expanded state.
      final after = buildTranscriptItems([
        ...base,
        _reasoning('a3', 'second'),
        _text('a4', 'All done.'),
        _summary('ts1', 8000),
      ]);
      final g2 = after[1] as WorkGroupItem;
      expect(g2.key, g.key);
      expect(g2.entries.map((e) => e.key).take(3).toList(), keysBefore);
      expect(g2.durationMs, 8000);
      expect(after[2], isA<TextItem>());
    });
  });

  group('WorkGroupView', () {
    testWidgets('collapses by default; expansion survives the group growing', (tester) async {
      final client = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 't');
      WorkGroupItem groupOf(List<Map<String, dynamic>> blocks) => buildTranscriptItems(blocks)[1] as WorkGroupItem;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: _Harness(
            group: groupOf([
              _user('u1', 'go'),
              _reasoning('a1', 'secret thoughts'),
              _toolCall('a2', 'c1', 'shell_command', title: 'Run ls', result: {'text': 'file.txt'}),
            ]),
            client: client,
          ),
        ),
      ));
      // Collapsed: only the header is visible.
      expect(find.text('Called 1 tool'), findsOneWidget);
      expect(find.text('Reasoned'), findsNothing);
      expect(find.text('secret thoughts'), findsNothing);

      // Expand the group: the work entries appear ("Reasoned" + tool call).
      await tester.tap(find.text('Called 1 tool'));
      await tester.pump();
      expect(find.text('Reasoned'), findsOneWidget);
      expect(find.text('Run ls'), findsOneWidget);
      expect(find.text('secret thoughts'), findsNothing);

      // Expand "Reasoned".
      await tester.tap(find.text('Reasoned'));
      await tester.pump();
      expect(find.text('secret thoughts'), findsOneWidget);

      // New agent action arrives: the same group grows and the turn finishes.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: _Harness(
            group: groupOf([
              _user('u1', 'go'),
              _reasoning('a1', 'secret thoughts'),
              _toolCall('a2', 'c1', 'shell_command', title: 'Run ls', result: {'text': 'file.txt'}),
              _reasoning('a3', 'more thoughts'),
              _toolCall('a4', 'c2', 'read_file_lines', title: 'Read a.txt', params: '{"path":"a.txt"}'),
              _text('a5', 'done'),
              _summary('ts1', 16000),
            ]),
            client: client,
          ),
        ),
      ));
      await tester.pump();
      // Header updates to "Worked for 16s", but the open "Reasoned" stays open.
      expect(find.text('Worked for 16s'), findsOneWidget);
      expect(find.text('secret thoughts'), findsOneWidget);
      expect(find.text('Reasoned'), findsNWidgets(2));
      expect(find.text('Read a.txt'), findsOneWidget);
    });
  });
}

/// Mirrors the screen: expanded state lives above the widgets, keyed by the
/// stable transcript keys.
class _Harness extends StatefulWidget {
  const _Harness({required this.group, required this.client});

  final WorkGroupItem group;
  final ApiClient client;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final Set<String> _openGroups = {};
  final Set<String> _openReasoning = {};
  final Set<String> _openTools = {};

  void _toggle(Set<String> set, String key) {
    setState(() {
      if (!set.add(key)) set.remove(key);
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    return WorkGroupView(
      group: g,
      client: widget.client,
      expanded: _openGroups.contains(g.key),
      onToggle: () => _toggle(_openGroups, g.key),
      reasoningExpanded: (k) => _openReasoning.contains(k),
      onToggleReasoning: (k) => _toggle(_openReasoning, k),
      callExpanded: (k) => _openTools.contains(k),
      onToggleCall: (k) => _toggle(_openTools, k),
    );
  }
}
