import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/app_settings.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/update_center.dart';
import 'package:pocket_harness/updater.dart';
import 'package:pocket_harness/widgets/menu_drawer.dart';
import 'package:pocket_harness/widgets/settings_sheet.dart';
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
  setUp(() {
    // Widget tests that open a swipe menu trigger refreshIfStale(); keep them
    // offline with a fake checker that answers "up to date".
    UpdateCenter.instance.configureForTests(
      currentVersion: () async => '2.0.0',
      check: ({String? currentVersion}) async => UpdateCheckResult(currentVersion: currentVersion ?? '2.0.0'),
    );
  });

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
      expect(prefs.getString(kUpdateCachedReleaseKey), isNull, reason: 'up to date clears the cache too');
    });

    test('a cached release lights the indicator while the network check is still running', () async {
      final cached = _release('2.1.0');
      SharedPreferences.setMockInitialValues({
        kUpdateCachedReleaseKey: jsonEncode(cached.toJson()),
      });
      final prefs = await SharedPreferences.getInstance();
      final gate = Completer<UpdateCheckResult>();
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) => gate.future,
      );
      addTearDown(center.dispose);

      final check = center.checkNow(prefs);
      await Future<void>.delayed(Duration.zero);
      expect(center.hasUpdate, isTrue, reason: 'the cache shows the update before the network answers');
      expect(center.available!.version, '2.1.0');

      gate.complete(const UpdateCheckResult(currentVersion: '2.0.0', error: 'offline'));
      await check;
      expect(center.lastError, 'offline');
      expect(center.hasUpdate, isTrue, reason: 'a failed check keeps the cached update');
    });

    test('a successful check caches the release for the next launch', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async =>
            UpdateCheckResult(release: _release('2.1.0'), currentVersion: '2.0.0'),
      );
      addTearDown(center.dispose);

      await center.checkNow(prefs);
      final raw = prefs.getString(kUpdateCachedReleaseKey);
      expect(raw, isNotNull);
      final decoded = ReleaseInfo.fromJson(Map<String, dynamic>.from(jsonDecode(raw!) as Map));
      expect(decoded.version, '2.1.0');
      expect(decoded.apkUrl, 'https://example.com/pocket-harness-2.1.0.apk');
    });

    test('automatic checks are skipped when the startup check setting is off', () async {
      final cached = _release('2.1.0');
      SharedPreferences.setMockInitialValues({
        AppSettings.kUpdateCheckOnStartupKey: false,
        kUpdateCachedReleaseKey: jsonEncode(cached.toJson()),
      });
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async {
          calls++;
          return const UpdateCheckResult(currentVersion: '2.0.0');
        },
      );
      addTearDown(center.dispose);

      await center.refreshIfStale(prefs);
      expect(calls, 0, reason: 'no automatic network check when the setting is off');
      expect(center.hasUpdate, isTrue, reason: 'the cached highlight is still shown');

      await center.checkNow(prefs);
      expect(calls, 1, reason: 'the manual Check for updates button still works');
      expect(center.hasUpdate, isFalse);
    });

    test('the periodic automatic check defaults to every 4 hours', () {
      expect(UpdateCenter.defaultPeriodicInterval, const Duration(hours: 4));
      expect(UpdateCenter.instance.periodicInterval, const Duration(hours: 4));
    });

    test('startPeriodic repeats the check every interval until stopped', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        periodicInterval: const Duration(milliseconds: 40),
        check: ({String? currentVersion}) async {
          calls++;
          return UpdateCheckResult(release: _release('2.1.0'), currentVersion: '2.0.0');
        },
      );
      addTearDown(center.dispose);

      center.startPeriodic(prefs);
      center.startPeriodic(prefs); // repeated calls must not arm a second timer
      await Future<void>.delayed(const Duration(milliseconds: 170));
      expect(calls, greaterThanOrEqualTo(2), reason: 'the periodic check repeats on its own');
      expect(calls, lessThanOrEqualTo(4), reason: 'one timer, not two');
      expect(center.hasUpdate, isTrue);
      expect(center.available!.version, '2.1.0');

      center.stopPeriodic();
      final after = calls;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(calls, after, reason: 'no checks after stopPeriodic');
    });

    test('the periodic check is controlled by the same automatic-checks switch', () async {
      SharedPreferences.setMockInitialValues({AppSettings.kUpdateCheckOnStartupKey: false});
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        periodicInterval: const Duration(milliseconds: 30),
        check: ({String? currentVersion}) async {
          calls++;
          return const UpdateCheckResult(currentVersion: '2.0.0');
        },
      );
      addTearDown(center.dispose);

      // The timer is armed even with the switch off, but it never asks the feed.
      center.startPeriodic(prefs);
      await Future<void>.delayed(const Duration(milliseconds: 110));
      expect(calls, 0, reason: 'the switch turns the periodic check off');

      // Turning the switch on resumes the periodic checks without a restart.
      await AppSettings.setUpdateCheckOnStartup(prefs, true);
      await Future<void>.delayed(const Duration(milliseconds: 110));
      expect(calls, greaterThanOrEqualTo(1), reason: 'checks resume when the switch is turned on');

      // Turning it off again stops the periodic checks.
      await AppSettings.setUpdateCheckOnStartup(prefs, false);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final atOff = calls;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(calls, atOff, reason: 'no periodic checks while the switch is off');
    });

    test('refreshIfStale reuses a fresh answer and retries right after an error', () async {
      final cached = _release('2.1.0');
      SharedPreferences.setMockInitialValues({
        kUpdateCachedReleaseKey: jsonEncode(cached.toJson()),
      });
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      var fail = true;
      final center = UpdateCenter(
        currentVersion: () async => '2.0.0',
        retryAfterError: Duration.zero,
        check: ({String? currentVersion}) async {
          calls++;
          if (fail) return const UpdateCheckResult(currentVersion: '2.0.0', error: 'offline');
          return UpdateCheckResult(release: _release('2.1.0'), currentVersion: '2.0.0');
        },
      );
      addTearDown(center.dispose);

      await center.refreshIfStale(prefs);
      expect(calls, 1);
      expect(center.lastError, 'offline');
      expect(center.hasUpdate, isTrue, reason: 'the cached release keeps the indicator lit after an error');

      fail = false;
      await center.refreshIfStale(prefs);
      expect(calls, 2, reason: 'after an error the next menu open retries');
      expect(center.lastError, isNull);
      expect(center.hasUpdate, isTrue);

      await center.refreshIfStale(prefs);
      expect(calls, 2, reason: 'a fresh successful answer is reused when the menu opens');
    });
  });

  group('Update available indicator', () {
    testWidgets('settings sheet turns automatic startup checks on and off', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      expect(AppSettings.updateCheckOnStartup(prefs), isTrue, reason: 'on by default');

      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showAppSettingsSheet(ctx, prefs: prefs),
              child: const Text('open settings'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open settings'));
      await tester.pumpAndSettle();

      final sw = find.byKey(const ValueKey('settings-update-startup'));
      await tester.ensureVisible(sw);
      await tester.pumpAndSettle();
      expect(find.text('Check for updates automatically'), findsOneWidget);
      expect(find.textContaining('every 4 hours'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(sw).value, isTrue);

      await tester.tap(sw);
      await tester.pumpAndSettle();
      expect(AppSettings.updateCheckOnStartup(prefs), isFalse);
      expect(prefs.getBool(AppSettings.kUpdateCheckOnStartupKey), isFalse);
      expect(tester.widget<SwitchListTile>(sw).value, isFalse);

      await tester.tap(sw);
      await tester.pumpAndSettle();
      expect(AppSettings.updateCheckOnStartup(prefs), isTrue);
    });

    testWidgets('connect screen drawer switches "Check for updates" to "Update available" live', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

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

    testWidgets('tapping Update available on the connect screen opens the update dialog after the drawer closes',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      UpdateCenter.instance.configureForTests(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async {
          // Slower than the drawer close animation: the dialog has to come from
          // the connect screen's own context, not from the closing drawer.
          await Future<void>.delayed(const Duration(milliseconds: 500));
          return UpdateCheckResult(release: _release('2.1.0'), currentVersion: currentVersion ?? '2.0.0');
        },
      );

      await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsOneWidget);

      await tester.tap(find.byKey(const Key('connect-check-updates')));
      // Frames for the drawer close animation: the drawer subtree is unmounted
      // once it finishes, before the update check (500 ms) answers.
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // The drawer closed, yet the update dialog opened from the connect screen.
      expect(find.byKey(const Key('connect-check-updates')), findsNothing);
      expect(find.text('PocketHarness 2.1.0 is available. You have 2.0.0.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Update'), findsOneWidget);
    });

    testWidgets('opening the swipe menu checks for updates and highlights a found release', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      var calls = 0;
      UpdateCenter.instance.configureForTests(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async {
          calls++;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return UpdateCheckResult(release: _release('2.1.0'), currentVersion: currentVersion ?? '2.0.0');
        },
      );

      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();
      expect(find.text('Update available'), findsNothing);

      // The check runs when the swipe menu is opened (not only after a manual
      // check / download).
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(find.byKey(const Key('connect-check-updates')), findsOneWidget);
      expect(find.text('Update available'), findsOneWidget);
      expect(find.text('Check for updates'), findsNothing);
      expect(find.byKey(const Key('connect-update-dot')), findsOneWidget);
    });

    testWidgets('opening the swipe menu highlights a cached update even if the network check fails',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        kUpdateCachedReleaseKey: jsonEncode(_release('2.1.0').toJson()),
      });
      final prefs = await SharedPreferences.getInstance();
      UpdateCenter.instance.configureForTests(
        currentVersion: () async => '2.0.0',
        check: ({String? currentVersion}) async =>
            UpdateCheckResult(currentVersion: currentVersion ?? '2.0.0', error: 'offline'),
      );

      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();

      expect(find.text('Update available'), findsOneWidget);
      expect(find.byKey(const Key('connect-update-dot')), findsOneWidget);
    });

    testWidgets('app menu tile shows Update available with the new version', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', scopes: const ['view']);
      addTearDown(client.close);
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
