import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:pocket_harness/support.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/menu_drawer.dart';
import 'package:pocket_harness/widgets/thank_you_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('support feed', () {
    test('parseSupportChannels keeps valid entries and skips broken ones', () {
      const body = '{"channels":['
          '{"id":"boosty","title":"Boosty","subtitle":"Monthly","url":"https://boosty.to/x","icon":"favorite"},'
          '{"title":"No url"},'
          '{"title":"Bad scheme","url":"ftp://x"},'
          '{"url":"https://no-title.example"},'
          '"junk"'
          ']}';
      final list = parseSupportChannels(body);
      expect(list, hasLength(1));
      expect(list.single.id, 'boosty');
      expect(list.single.title, 'Boosty');
      expect(list.single.subtitle, 'Monthly');
      expect(list.single.url, 'https://boosty.to/x');
      expect(list.single.icon, 'favorite');

      // A bare array and defaults for optional fields work too.
      final bare = parseSupportChannels('[{"title":"Ko-fi","url":"https://ko-fi.com/x"}]');
      expect(bare.single.title, 'Ko-fi');
      expect(bare.single.subtitle, '');
      expect(bare.single.icon, 'heart');

      expect(parseSupportChannels('not json'), isEmpty);
      expect(parseSupportChannels('{"channels":"nope"}'), isEmpty);
    });

    test('supportIcon maps known keys and falls back to a heart', () {
      expect(supportIcon('favorite'), Icons.favorite_rounded);
      expect(supportIcon('star'), Icons.star_rounded);
      expect(supportIcon('crypto'), Icons.currency_bitcoin_rounded);
      expect(supportIcon('unknown'), Icons.volunteer_activism_rounded);
    });
  });

  group('ThankYouSheet', () {
    testWidgets('lists configured channels, opens them and falls back to the error line', (tester) async {
      final opened = <Uri>[];
      var allow = true;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showThankYouSheet(
                  ctx,
                  openUrl: (uri) async {
                    opened.add(uri);
                    return allow;
                  },
                  loadChannels: () async => const [
                    SupportChannel(
                      id: 'boosty',
                      title: 'Boosty',
                      subtitle: 'Monthly support',
                      url: 'https://boosty.to/demo',
                      icon: 'favorite',
                    ),
                  ],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('thank-you-sheet')), findsOneWidget);
      expect(find.text('SUPPORT THE PROJECT'), findsOneWidget);
      expect(find.text('Boosty'), findsOneWidget);
      expect(find.text('Monthly support'), findsOneWidget);
      expect(find.text('FREE WAYS TO HELP'), findsOneWidget);
      expect(find.byKey(const ValueKey('support-star')), findsOneWidget);
      expect(find.byKey(const ValueKey('support-issue')), findsOneWidget);
      expect(find.byKey(const ValueKey('support-share')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('support-channel-boosty')));
      await tester.pumpAndSettle();
      expect(opened.single.toString(), 'https://boosty.to/demo');
      expect(find.byKey(const ValueKey('support-error')), findsNothing);

      // A failed launch shows an inline error instead of a dead tap.
      allow = false;
      await tester.tap(find.byKey(const ValueKey('support-star')));
      await tester.pumpAndSettle();
      expect(opened.last.toString(), kRepoUrl);
      expect(find.byKey(const ValueKey('support-error')), findsOneWidget);
      expect(find.text('Could not open the link'), findsOneWidget);
    });

    testWidgets('hides the donation section until channels exist', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showThankYouSheet(
                  ctx,
                  openUrl: (_) async => true,
                  loadChannels: () async => const [],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('thank-you-sheet')), findsOneWidget);
      expect(find.text('SUPPORT THE PROJECT'), findsNothing);
      expect(find.text('FREE WAYS TO HELP'), findsOneWidget);
      expect(find.byKey(const ValueKey('support-share')), findsOneWidget);
    });

    testWidgets('Tell a friend copies the project link and confirms inline', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showThankYouSheet(
                  ctx,
                  openUrl: (_) async => true,
                  loadChannels: () async => const [],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Copy the project link'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('support-share')));
      await tester.pump();
      expect(copied, kRepoUrl);
      expect(find.text('Link copied'), findsOneWidget);
      expect(find.text('Copy the project link'), findsNothing);

      // The confirmation resets after a moment.
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Copy the project link'), findsOneWidget);
      expect(find.text('Link copied'), findsNothing);
    });
  });

  group('Thank the author entry points', () {
    testWidgets('connect screen swipe menu has the button and opens the sheet', (tester) async {
      SharedPreferences.setMockInitialValues({'app_role_v1': 'user'});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      final btn = find.byKey(const Key('connect-thank-you'));
      expect(btn, findsOneWidget);
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('thank-you-sheet')), findsOneWidget);
      expect(find.text('Thank the author'), findsOneWidget);
      expect(find.text('Star on GitHub'), findsOneWidget);
      expect(find.text('Tell a friend'), findsOneWidget);
    });

    testWidgets('session/home swipe menu has the button at the bottom and opens the sheet', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(baseUrl: _kBase, token: 'tok', scopes: const ['view']);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => AppMenuDrawer(
              client: client,
              prefs: prefs,
              hostname: 'PC',
              onClose: () {},
              onConnectionInfo: () {},
              onGoToConnect: ({String? url}) {},
              onDisconnect: () {},
            ),
          ),
        ),
      ));
      final item = find.byKey(const ValueKey('menu-thank-you'));
      expect(item, findsOneWidget);
      expect(find.text('Thank the author'), findsOneWidget);

      // Sits above the Disconnect row at the bottom of the menu.
      final disconnect = find.text('Disconnect');
      expect(disconnect, findsOneWidget);
      expect(tester.getTopLeft(item).dy, lessThan(tester.getTopLeft(disconnect).dy));

      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('thank-you-sheet')), findsOneWidget);
      expect(find.text('Star on GitHub'), findsOneWidget);
    });
  });
}
