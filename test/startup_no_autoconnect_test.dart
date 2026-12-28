import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/app_settings.dart';
import 'package:pocket_harness/l10n.dart';
import 'package:pocket_harness/main.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:pocket_harness/screens/home_screen.dart';
import 'package:pocket_harness/screens/host_screen.dart';
import 'package:pocket_harness/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kBase = 'http://10.0.2.2:8787';
const _kToken = 'phd_device_key';

Map<String, Object> _prefs(String role, {bool held = false}) => {
      'app_role_v1': role,
      'bridge_url': _kBase,
      'bridge_token': _kToken,
      'bridge_hostname': 'TestPC',
      'bridge_scopes': 'view,send',
      'bridge_device': 'Pixel',
      'update_checked_at': DateTime.now().millisecondsSinceEpoch,
      AppSettings.kUpdateCheckOnStartupKey: false,
      if (held) 'stopped_on_pc:$_kBase': true,
    };

Future<void> _settle(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  setUp(() {
    ThemeController.instance.resetForTests();
    L10n.language.value = 'en';
  });

  testWidgets('user role: a saved host opens the connect screen prefilled, no silent sign-in', (tester) async {
    SharedPreferences.setMockInitialValues(_prefs('user'));
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
    await _settle(tester);

    expect(find.byType(ConnectScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text('10.0.2.2:8787'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    // The old startup path signed in silently through flutter_test's HTTP stub
    // (400) and showed that transport error on the connect screen.
    expect(find.textContaining('Could not reach'), findsNothing);
    expect(find.text('Remote control was stopped on the PC. Tap Connect to sign in again.'), findsNothing);
  });

  testWidgets('host role: a saved host opens the connect screen prefilled and does not start hosting', (tester) async {
    SharedPreferences.setMockInitialValues(_prefs('host'));
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
    await _settle(tester);

    expect(find.byType(ConnectScreen), findsOneWidget);
    expect(find.byType(HostScreen), findsNothing);
    expect(find.byKey(const Key('host-screen')), findsNothing);
    expect(find.byKey(const Key('connect-host-banner')), findsOneWidget);
    expect(find.text('10.0.2.2:8787'), findsOneWidget);
    expect(find.text('Connecting to the PC…'), findsNothing);
  });

  testWidgets('a stop hold adds the notice to the prefilled connect screen (host and user)', (tester) async {
    for (final role in ['user', 'host']) {
      SharedPreferences.setMockInitialValues(_prefs(role, held: true));
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
      await _settle(tester);

      expect(find.byType(ConnectScreen), findsOneWidget, reason: role);
      expect(find.text('Remote control was stopped on the PC. Tap Connect to sign in again.'), findsOneWidget, reason: role);
      expect(find.text('10.0.2.2:8787'), findsOneWidget, reason: role);
    }
  });
}
