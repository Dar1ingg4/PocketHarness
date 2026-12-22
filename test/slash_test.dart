import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/control_text.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/slash_commands.dart';
import 'package:pocket_harness/widgets/slash_command_panel.dart';

const _commands = [
  SlashCommand(
    id: 'install-skill',
    keyword: '/install-skill',
    label: 'Install Skill',
    description: 'Install a skill from a file, a folder, or a URL',
    mode: 'template',
  ),
  SlashCommand(
    id: 'archive',
    keyword: '/archive',
    label: 'Archive',
    description: 'Archive this chat',
  ),
  SlashCommand(
    id: 'rename',
    keyword: '/rename',
    label: 'Rename Session',
    description: 'Rename this session',
    mode: 'dialog',
    args: 'new name',
  ),
  SlashCommand(
    id: 'compact',
    keyword: '/compact',
    label: 'Compact',
    description: 'Summarize and replace older context',
  ),
  SlashCommand(
    id: 'code-review',
    keyword: '/review',
    label: 'Code Review',
    description: 'Review code changes',
    mode: 'card',
    aliases: ['/code-review'],
  ),
];

void main() {
  group('parseSlashInput', () {
    test('parses keywords with and without arguments', () {
      final a = parseSlashInput('/compact')!;
      expect(a.key, 'compact');
      expect(a.args, '');
      final b = parseSlashInput('  /rename  My new chat  ')!;
      expect(b.key, 'rename');
      expect(b.args, 'My new chat');
      final c = parseSlashInput('/code-review')!;
      expect(c.key, 'code-review');
    });

    test('ignores ordinary messages that merely start with a slash', () {
      expect(parseSlashInput('/usr/bin is broken'), isNull);
      expect(parseSlashInput('hello /compact'), isNull);
      expect(parseSlashInput('/'), isNull);
      expect(parseSlashInput('/123'), isNull);
      expect(parseSlashInput(''), isNull);
    });
  });

  group('findSlashCommand', () {
    test('matches id, keyword, alias and label', () {
      expect(findSlashCommand(_commands, '/compact')?.id, 'compact');
      expect(findSlashCommand(_commands, 'compact')?.id, 'compact');
      expect(findSlashCommand(_commands, 'Compact')?.id, 'compact');
      expect(findSlashCommand(_commands, 'Rename Session')?.id, 'rename');
      expect(findSlashCommand(_commands, 'rename-session')?.id, 'rename');
      expect(findSlashCommand(_commands, '/review')?.id, 'code-review');
      expect(findSlashCommand(_commands, '/code-review')?.id, 'code-review');
      expect(findSlashCommand(_commands, '/nope'), isNull);
      expect(findSlashCommand(_commands, ''), isNull);
    });
  });

  group('filterSlashCommands', () {
    test('empty query lists everything', () {
      expect(filterSlashCommands(_commands, ''), hasLength(5));
    });

    test('matches tokens anywhere in label/keyword, prefix first', () {
      final c = filterSlashCommands(_commands, 'c');
      expect(c.map((e) => e.id).toList(), ['compact', 'code-review', 'archive']); // prefix matches first, then contains
      expect(filterSlashCommands(_commands, 'co').map((e) => e.id), ['compact', 'code-review']);
      expect(filterSlashCommands(_commands, 'com').map((e) => e.id), ['compact']);
      expect(filterSlashCommands(_commands, 'review').map((e) => e.id), ['code-review']);
      expect(filterSlashCommands(_commands, 'skill').map((e) => e.id), ['install-skill']);
      expect(filterSlashCommands(_commands, 'xyz'), isEmpty);
    });
  });

  group('planSlashSend', () {
    test('runs built-in commands typed with their keyword', () {
      final p = planSlashSend(_commands, '/compact');
      expect(p.kind, SlashSendKind.run);
      expect(p.command?.id, 'compact');
      expect(p.args, '');
    });

    test('passes arguments to commands that take them', () {
      final p = planSlashSend(_commands, '/rename Project notes');
      expect(p.kind, SlashSendKind.run);
      expect(p.command?.id, 'rename');
      expect(p.args, 'Project notes');
    });

    test('asks for the argument when a command needs one', () {
      final p = planSlashSend(_commands, '/rename');
      expect(p.kind, SlashSendKind.needArgs);
      expect(p.command?.id, 'rename');
    });

    test('the command id works as well as the keyword', () {
      final p = planSlashSend(_commands, '/code-review');
      expect(p.kind, SlashSendKind.run);
      expect(p.command?.id, 'code-review');
    });

    test('extra words after a direct command make it ordinary text', () {
      expect(planSlashSend(_commands, '/compact please').kind, SlashSendKind.message);
    });

    test('a partial query asks to pick from the list instead of sending', () {
      expect(planSlashSend(_commands, '/co').kind, SlashSendKind.pick);
      expect(planSlashSend(_commands, '/xyz').kind, SlashSendKind.message);
    });

    test('plain messages stay messages', () {
      expect(planSlashSend(_commands, 'hello').kind, SlashSendKind.message);
      expect(planSlashSend(_commands, '/usr/bin is broken').kind, SlashSendKind.message);
      expect(planSlashSend(const [], '/compact').kind, SlashSendKind.message);
    });
  });

  group('models', () {
    test('SlashCommandsResult parses the gateway payload', () {
      final r = SlashCommandsResult.fromJson({
        'ok': true,
        'supported': true,
        'source': 'ui',
        'commands': [
          {
            'id': 'compact',
            'keyword': '/compact',
            'label': 'Compact',
            'description': 'Summarize and replace older context',
            'mode': 'direct',
            'aliases': ['/c'],
          },
          {
            'id': 'rename',
            'keyword': '/rename',
            'label': 'Rename Session',
            'description': 'Rename this session',
            'mode': 'dialog',
            'args': 'new name',
          },
          {'id': '', 'label': 'broken'},
        ],
      });
      expect(r.ok, isTrue);
      expect(r.source, 'ui');
      expect(r.commands, hasLength(2));
      expect(r.commands.first.takesArgs, isFalse);
      expect(r.commands.first.aliases, ['/c']);
      expect(r.commands[1].takesArgs, isTrue);
      expect(SlashCommandsResult.fromJson({'ok': true, 'supported': false}).supported, isFalse);
    });

    test('SlashCommand flags: needsDesktop and takesArgs', () {
      const card = SlashCommand(id: 'code-review', keyword: '/review', label: 'Code Review', mode: 'card');
      const tpl = SlashCommand(id: 'create-skill', keyword: '/create-skill', label: 'Create Skill', mode: 'template');
      const direct = SlashCommand(id: 'compact', keyword: '/compact', label: 'Compact');
      expect(card.needsDesktop, isTrue);
      expect(tpl.needsDesktop, isTrue);
      expect(direct.needsDesktop, isFalse);
      expect(direct.takesArgs, isFalse);
    });

    test('ControlResult carries slash_command fields', () {
      final r = ControlResult.fromJson({
        'ok': true,
        'slashCommand': 'compact',
        'label': 'Compact',
        'keyword': '/compact',
        'ui': 'direct',
        'cleared': true,
      });
      expect(r.ok, isTrue);
      expect(r.slashCommand, 'compact');
      expect(r.slashLabel, 'Compact');
      expect(r.ui, 'direct');
    });

    test('slash command error codes have friendly text', () {
      expect(controlErrorText('unknown_slash_command'), contains('not supported'));
      expect(controlErrorText('slash_command_not_found'), contains('command'));
      expect(controlErrorText('slash_menu_not_opened'), contains('command menu'));
      expect(controlErrorText('slash_command_failed'), contains('did not run'));
      expect(controlErrorText('unexpected_arguments'), contains('does not take'));
    });
  });

  group('SlashCommandPanel', () {
    testWidgets('renders suggestions and reports the tapped command', (tester) async {
      SlashCommand? tapped;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SlashCommandPanel(
            commands: _commands,
            query: '',
            onTap: (c) => tapped = c,
          ),
        ),
      ));
      expect(find.byKey(const ValueKey('slash-panel')), findsOneWidget);
      expect(find.text('Compact'), findsOneWidget);
      expect(find.text('Summarize and replace older context'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('slash-cmd-compact')));
      expect(tapped?.id, 'compact');
    });

    testWidgets('shows what Send will do for a typed command', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: SlashCommandPanel(active: SlashCommand(id: 'compact', keyword: '/compact', label: 'Compact', description: 'Summarize and replace older context')),
        ),
      ));
      expect(find.text('/compact'), findsOneWidget);
      expect(find.textContaining('Tap Send to run this command'), findsOneWidget);
    });

    testWidgets('shows a rename hint with and without a new name', (tester) async {
      const rename = SlashCommand(id: 'rename', keyword: '/rename', label: 'Rename Session', mode: 'dialog', args: 'new name');
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SlashCommandPanel(active: rename))));
      expect(find.textContaining('/rename Project notes'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SlashCommandPanel(active: rename, activeArgs: 'Notes')),
      ));
      expect(find.textContaining('rename this chat to “Notes”'), findsOneWidget);
    });

    testWidgets('shows a loading row before the list arrives', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SlashCommandPanel(loading: true))));
      expect(find.text('Loading commands…'), findsOneWidget);
    });
  });
}
