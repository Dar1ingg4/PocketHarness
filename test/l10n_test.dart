import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/l10n.dart';
import 'package:pocket_harness/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() async {
    L10n.language.value = 'en';
  });

  group('L10n.lookup', () {
    test('English is the source language and passes through unchanged', () {
      expect(L10n.lookup('en', 'Connect'), 'Connect');
      expect(L10n.lookup('en', 'Updated 5m'), 'Updated 5m');
    });

    test('Russian exact strings are translated', () {
      expect(L10n.lookup('ru', 'Connect'), 'Подключиться');
      expect(L10n.lookup('ru', 'Settings'), 'Настройки');
      expect(L10n.lookup('ru', 'Weekly usage limit'), 'Недельный лимит');
    });

    test('placeholders {0}, {1} are filled from the live text', () {
      expect(L10n.lookup('ru', 'Updated 5m'), 'Обновлено 5m');
      expect(L10n.lookup('ru', 'Resets Dec 28, 3:00 AM'), 'Сброс Dec 28, 3:00 AM');
      expect(L10n.lookup('ru', '3 queued'), 'В очереди: 3');
      expect(L10n.lookup('ru', '3 new messages'), 'Новых сообщений: 3');
      expect(L10n.lookup('ru', '1 new message'), 'Новое сообщение: 1');
      expect(
        L10n.lookup('ru', 'Add a new name after /rename — e.g. /rename Project notes'),
        'Добавьте new name после /rename — например, /rename Заметки проекта',
      );
      expect(
        L10n.lookup('ru', 'Disconnected from MyPC'),
        'Отключено от MyPC',
      );
      expect(
        L10n.lookup('ru', 'PocketHarness 2.1.1 is available · you have 2.1.0'),
        'Доступна PocketHarness 2.1.1 · у вас 2.1.0',
      );
      expect(
        L10n.lookup('ru', 'PocketHarness 2.1.1 is available'),
        'PocketHarness 2.1.1 доступна',
      );
    });

    test('unknown strings fall back to English', () {
      expect(L10n.lookup('ru', 'Some agent output that is not UI copy'), 'Some agent output that is not UI copy');
      expect(L10n.lookup('ru', ''), '');
      expect(L10n.lookup('xx', 'Connect'), 'Connect');
    });

    test('resolve: system language or an explicit preference', () {
      expect(L10n.resolve('system', systemCode: 'ru'), 'ru');
      expect(L10n.resolve('system', systemCode: 'en'), 'en');
      expect(L10n.resolve('system', systemCode: 'sv'), 'en');
      expect(L10n.resolve('de'), 'de');
      expect(L10n.resolve('nope'), 'en');
    });
  });

  testWidgets('the connect screen follows the saved language and switches live', (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'ru'});
    final prefs = await SharedPreferences.getInstance();
    await L10n.load(prefs);
    expect(L10n.language.value, 'ru');

    await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
    await tester.pumpAndSettle();
    expect(find.text('Ваш ИИ-агент всегда в кармане'), findsOneWidget);
    expect(find.text('Подключиться'), findsOneWidget);
    expect(find.text('Connect'), findsNothing);

    await L10n.setPreference(prefs, 'en');
    await tester.pumpAndSettle();
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Your AI agent harness in your pocket'), findsOneWidget);

    await L10n.setPreference(prefs, 'system');
  });
}
