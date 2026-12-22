import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/update_center.dart';
import 'package:pocket_harness/updater.dart';
import 'package:pocket_harness/widgets/menu_drawer.dart';
import 'package:shared_preferences/shared_preferences.dart';

ReleaseInfo _release(String version) => ReleaseInfo(
      version: version,
      tag: 'v$version',
      name: 'PocketHarness $version',
      apkUrl: 'https://example.com/pocket-harness-$version.apk',
      apkName: 'pocket-harness-$version.apk',
      apkSize: 1000,
    );

void main() {
  tearDown(() {
    UpdateCenter.instance.resetForTests();
  });

  group('UpdateCenter', () {
    test('startup check runs even after a recent check and updates the state once', () async {
      SharedPreferences.setMockInitialValues({
        kUpdateLastCheckKey: DateTime.now().millisecondsSinceEpoch,
      });
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async {
          calls++;
          return UpdateCheckResult(release: _release('2.0.1'), currentVersion: currentVersion ?? '2.0.0');
        },
      );
      addTearDown(center.dispose);
      var notifications = 0;
      center.addListener(() => notifications++);

      await center.checkAtStartup(prefs);

      expect(calls, 1, reason: 'the startup check is not skipped because of a recent timestamp');
      expect(center.currentVersion, '2.0.0');
      expect(center.hasUpdate, isTrue);
      expect(center.available!.version, '2.0.1');
      expect(center.checking, isFalse);
      expect(prefs.getInt(kUpdateLastCheckKey), greaterThan(0));
      expect(notifications, greaterThanOrEqualTo(2), reason: 'checking toggles and the result are notified');

      // A second startup call in the same process does not hit the network again.
      await center.checkAtStartup(prefs);
      expect(calls, 1);
    });

    test('concurrent startup + manual checks share one in-flight request', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final gate = Completer<UpdateCheckResult>();
      var calls = 0;
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) {
          calls++;
          return gate.future;
        },
      );
      addTearDown(center.dispose);

      final startup = center.checkAtStartup(prefs);
      final manual = center.checkNow(prefs);
      await Future<void>.delayed(Duration.zero);
      expect(calls, 1);
      expect(center.checking, isTrue);

      gate.complete(UpdateCheckResult(release: _release('2.1.0'), currentVersion: '2.0.0'));
      await Future.wait([startup, manual]);

      expect(calls, 1);
      expect(center.available!.version, '2.1.0');
      expect(center.checking, isFalse);
    });

    test('an error keeps a known update; a successful up-to-date check clears it', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var mode = 'update';
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async {
          if (mode == 'update') {
            return UpdateCheckResult(release: _release('2.1.0'), currentVersion: '2.0.0');
          }
          if (mode == 'error') {
            return const UpdateCheckResult(currentVersion: '2.0.0', error: 'offline');
          }
          return const UpdateCheckResult(currentVersion: '2.0.0');
        },
      );
      addTearDown(center.dispose);

      await center.checkNow(prefs);
      expect(center.hasUpdate, isTrue);

      mode = 'error';
      await center.checkNow(prefs);
      expect(center.lastError, 'offline');
      expect(center.hasUpdate, isTrue, reason: 'a network error must not hide an available update');

      mode = 'current';
      await center.checkNow(prefs);
      expect(center.lastError, isNull);
      expect(center.hasUpdate, isFalse, reason: 'up to date clears the indicator');
    });
  });

  group('Update available indicator', () {
    testWidgets('connect screen drawer switches "Check for updates" to "Update available" live', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      UpdateCenter.instance.resetForTests();

      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('connect-check-updates')), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);
      expect(find.byKey(const Key('connect-update-dot')), findsNothing);

      UpdateCenter.instance.seedForTests(currentVersion: '2.0.0', available: _release('2.1.0'));
      await tester.pump();

      expect(find.text('Update available'), findsOneWidget);
      expect(find.text('Check for updates'), findsNothing);
      expect(find.byKey(const Key('connect-update-dot')), findsOneWidget);

      UpdateCenter.instance.seedForTests(currentVersion: '2.0.0');
      await tester.pump();

      expect(find.text('Check for updates'), findsOneWidget);
      expect(find.text('Update available'), findsNothing);
      expect(find.byKey(const Key('connect-update-dot')), findsNothing);
    });

    testWidgets('app menu tile shows Update available with the new version', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', scopes: const ['view']);
      addTearDown(client.close);
      UpdateCenter.instance.resetForTests();
      UpdateCenter.instance.seedForTests(currentVersion: '2.1.0', available: _release('2.2.0'));

      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        // The test font (Ahem) is wider than Roboto; shrink it so the row fits the drawer.
        builder: (ctx, child) => MediaQuery(
          data: MediaQuery.of(ctx).copyWith(textScaler: const TextScaler.linear(0.8)),
          child: child!,
        ),
        home: Scaffold(
          body: AppMenuDrawer(
            client: client,
            prefs: prefs,
            hostname: 'TestPC',
            onClose: () {},
            onConnectionInfo: () {},
            onGoToConnect: ({String? url}) {},
            onDisconnect: () {},
            onCheckUpdates: () {},
            appVersion: '2.1.0',
          ),
        ),
      ));
      await tester.pump();

      final tile = find.byKey(const ValueKey('menu-check-updates'));
      expect(tile, findsOneWidget);
      expect(find.descendant(of: tile, matching: find.text('Update available')), findsOneWidget);
      expect(find.text('Check for updates'), findsNothing);
      expect(find.descendant(of: tile, matching: find.byKey(const ValueKey('menu-update-dot'))), findsOneWidget);
      expect(find.text('PocketHarness 2.2.0 is available · you have 2.1.0'), findsOneWidget);

      UpdateCenter.instance.seedForTests(currentVersion: '2.1.0');
      await tester.pump();

      expect(find.descendant(of: tile, matching: find.text('Check for updates')), findsOneWidget);
      expect(find.text('Update available'), findsNothing);
      expect(find.byKey(const ValueKey('menu-update-dot')), findsNothing);
      expect(find.text('PocketHarness 2.1.0'), findsOneWidget);
    });
  });
}
