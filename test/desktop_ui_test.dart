import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/desktop/desktop_models.dart';
import 'package:pocket_harness/desktop/gateway_controller.dart';
import 'package:pocket_harness/desktop/ui/access_page.dart';
import 'package:pocket_harness/desktop/ui/access_widgets.dart';
import 'package:pocket_harness/desktop/ui/appearance_settings.dart';
import 'package:pocket_harness/desktop/ui/connections_page.dart';
import 'package:pocket_harness/desktop/ui/desktop_shell.dart';
import 'package:pocket_harness/desktop/ui/desktop_theme.dart';
import 'package:pocket_harness/desktop/ui/format.dart';
import 'package:pocket_harness/desktop/ui/overview_page.dart';
import 'package:pocket_harness/desktop/ui/security_page.dart';
import 'package:pocket_harness/l10n.dart';
import 'package:pocket_harness/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _scopes = [
  ScopeInfo(id: 'view', label: 'View everything'),
  ScopeInfo(id: 'send', label: 'Send tasks'),
  ScopeInfo(id: 'models', label: 'Change the model'),
  ScopeInfo(id: 'admin', label: 'Administer'),
];

Overview _overview() => Overview.fromJson({
      'version': '2.4.0',
      'hostname': 'WORKSTATION',
      'passwordSet': true,
      'passwordUpdatedAt': 1700000000000,
      'scopes': [for (final s in _scopes) {'id': s.id, 'label': s.label}],
      'pending': [
        {'id': 'r1', 'deviceName': 'Pixel 9', 'platform': 'android', 'ip': '100.100.1.2', 'status': 'pending', 'createdAt': DateTime.now().millisecondsSinceEpoch, 'expiresAt': DateTime.now().millisecondsSinceEpoch + 60000},
      ],
      'devices': [
        {'id': 'd1', 'name': 'Pixel 9', 'platform': 'android', 'scopes': ['view', 'send'], 'remembered': true, 'lastSeenAt': 1700000000000},
        {'id': 'd2', 'name': 'Old tablet', 'platform': 'android', 'scopes': ['view'], 'remembered': false},
      ],
      'serverTime': DateTime.now().millisecondsSinceEpoch,
    });

NetStatus _net({bool firewall = false}) => NetStatus.fromJson({
      'mode': 'managed',
      'port': 8787,
      'variants': [
        {
          'id': 'tailscale',
          'label': 'Tailscale',
          'state': 'ok',
          'enabled': true,
          'available': true,
          'address': '100.122.34.95',
          'hostPort': '100.122.34.95:8787',
          'bound': true,
          'conditions': [
            {'ok': true, 'text': 'Tailscale is connected (100.122.34.95)'},
            {'ok': true, 'text': 'Gateway is listening on 100.122.34.95:8787'},
          ],
        },
        {
          'id': 'wifi',
          'label': 'Wi-Fi',
          'state': firewall ? 'ok' : 'unavailable',
          'enabled': true,
          'available': firewall,
          'address': '192.168.1.20',
          'hostPort': '192.168.1.20:8787',
          'bound': firewall,
          'conditions': [
            {'ok': true, 'text': 'Wi-Fi adapter is connected'},
            {'ok': false, 'text': 'Windows Firewall allows incoming TCP 8787', if (firewall) 'fix': 'firewall'},
          ],
        },
      ],
    });

Future<GatewayController> _runningController() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = GatewayController(prefs);
  c.phase = GatewayPhase.running;
  c.overview = _overview();
  c.net = _net(firewall: true);
  return c;
}

Widget _wrap(Widget child) => MaterialApp(theme: buildDesktopTheme(), home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  setUp(() {
    L10n.language.value = 'en';
    ThemeController.instance.resetForTests();
  });
  tearDown(() {
    ThemeController.instance.resetForTests();
    L10n.language.value = 'en';
  });

  group('pure helpers', () {
    test('orderedScopes keeps the canonical order and drops unknown ids', () {
      expect(orderedScopes({'host', 'send', 'view', 'nope'}), ['view', 'send', 'host']);
    });

    test('sameScopeSet compares without order', () {
      expect(sameScopeSet(['view', 'send'], {'send', 'view'}), isTrue);
      expect(sameScopeSet(['view'], ['view', 'send']), isFalse);
    });

    test('time formatters', () {
      final ms = DateTime(2026, 3, 4, 9, 5, 7).millisecondsSinceEpoch;
      expect(formatClock(ms), '09:05:07');
      expect(formatDateTime(ms), '04.03.2026 09:05');
      expect(formatClock(0), '—');
      expect(formatCountdown(0), '00:00');
      expect(formatCountdown(61000), '01:01');
      expect(formatCountdown(299000), '04:59');
    });

    test('auditSummary lists fields', () {
      final e = AuditEvent.fromJson({'t': 1, 'type': 'request.approved', 'name': 'Pixel', 'scopes': ['view', 'send'], 'remembered': true});
      final s = auditSummary(e);
      expect(s, contains('name: Pixel'));
      expect(s, contains('scopes: view,send'));
      expect(s, contains('remembered: yes'));
    });
  });

  Future<void> useViewport(WidgetTester tester, [Size size = const Size(1400, 1000)]) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('overview shows pending request, stats, gateway and host', (tester) async {
    await useViewport(tester);
    final c = await _runningController();
    addTearDown(c.dispose);
    c.health = GatewayHealth.fromJson({'version': '2.4.0', 'hostname': 'WORKSTATION', 'harness': {'id': 'bionic', 'name': 'Bionic'}});
    c.host = HostStatus.fromJson({'connected': true, 'device': {'name': 'Phone host', 'platform': 'android'}, 'capabilities': ['view'], 'connectedAt': 1700000000000});
    await tester.pumpWidget(_wrap(OverviewPage(controller: c, onNavigate: (_) {})));
    await tester.pump();
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(find.text('Remember this device'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
    expect(find.text('Deny'), findsOneWidget);
    expect(find.text('Access requests'), findsOneWidget);
    expect(find.text('Devices'), findsOneWidget);
    expect(find.text('Remote-control password'), findsWidgets);
    expect(find.text('Pixel 9'), findsWidgets);
    expect(find.text('Phone host'), findsWidgets);
    expect(find.text('Disconnect host'), findsOneWidget);
    expect(find.text('Harness'), findsOneWidget);
    expect(find.text('Restart'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
  });

  testWidgets('connections shows live addresses, numbered checks and the firewall action', (tester) async {
    await useViewport(tester);
    final c = await _runningController();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrap(ConnectionsPage(controller: c)));
    await tester.pump();
    expect(find.text('Tailscale'), findsOneWidget);
    expect(find.text('Wi-Fi'), findsOneWidget);
    expect(find.text('Active'), findsNWidgets(2));
    expect(find.textContaining('100.122.34.95:8787'), findsWidgets);
    expect(find.textContaining('192.168.1.20:8787'), findsWidgets);
    expect(find.text('1.'), findsNWidgets(2));
    expect(find.text('2.'), findsNWidgets(2));
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.text('Allow in Windows Firewall'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
  });

  testWidgets('connections marks an unavailable variant in red without the firewall action', (tester) async {
    await useViewport(tester);
    final c = await _runningController();
    addTearDown(c.dispose);
    c.net = _net();
    await tester.pumpWidget(_wrap(ConnectionsPage(controller: c)));
    await tester.pump();
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Allow in Windows Firewall'), findsNothing);
  });

  testWidgets('access lists devices and keeps save disabled until permissions change', (tester) async {
    await useViewport(tester, const Size(1400, 2400));
    final c = await _runningController();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrap(AccessPage(controller: c)));
    await tester.pump();
    expect(find.text('Pixel 9'), findsWidgets);
    expect(find.text('Old tablet'), findsOneWidget);
    expect(find.text('Remembered'), findsOneWidget);
    expect(find.text('Session'), findsOneWidget);
    List<FilledButton> saveButtons() => tester
        .widgetList<FilledButton>(find.ancestor(of: find.text('Save permissions'), matching: find.byWidgetPredicate((w) => w is FilledButton)))
        .toList();
    expect(saveButtons().length, 2);
    expect(saveButtons()[0].onPressed, isNull);
    expect(saveButtons()[1].onPressed, isNull);
    final deviceScopes = find.descendant(of: find.byType(ScopeSelector).at(1), matching: find.text('Change the model'));
    await tester.ensureVisible(deviceScopes);
    await tester.pumpAndSettle();
    await tester.tap(deviceScopes);
    await tester.pump();
    expect(saveButtons()[0].onPressed, isNotNull);
    expect(saveButtons()[1].onPressed, isNull);
  });

  testWidgets('security rejects a short password before calling the gateway', (tester) async {
    await useViewport(tester, const Size(1400, 1400));
    final c = await _runningController();
    addTearDown(c.dispose);
    await tester.pumpWidget(_wrap(SecurityPage(controller: c)));
    await tester.pump();
    expect(find.text('Set'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '12345');
    await tester.tap(find.widgetWithText(FilledButton, 'Save password'));
    await tester.pump();
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
  });

  testWidgets('appearance switches theme and accent, opens custom palettes and the custom theme preview', (tester) async {
    await useViewport(tester, const Size(1400, 1600));
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final tc = ThemeController.instance;
    await tester.pumpWidget(_wrap(AppearanceSettings(prefs: prefs)));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('desktop-theme-light')));
    await tester.pump();
    expect(tc.theme, 'light');
    await tester.tap(find.byKey(const ValueKey('desktop-accent-green')));
    await tester.pump();
    expect(tc.accent, 'green');
    await tester.tap(find.byKey(const ValueKey('desktop-accent-custom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('desktop-accent-custom-sv')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desktop-accent-custom-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('desktop-accent-custom-sv')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('desktop-text-custom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('desktop-text-custom-sv')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('desktop-text-custom-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('desktop-theme-custom')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('desktop-theme-preview')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('desktop-theme-preview')), findsNothing);
  });

  testWidgets('desktop shell switches sections from the sidebar', (tester) async {
    await useViewport(tester);
    final c = await _runningController();
    addTearDown(c.dispose);
    await tester.pumpWidget(MaterialApp(theme: buildDesktopTheme(), home: DesktopShell(controller: c, prefs: c.prefs)));
    await tester.pump();
    expect(find.text('Overview'), findsWidgets);
    await tester.tap(find.text('Connections').first);
    await tester.pump();
    expect(find.textContaining('Where the phone can reach this PC'), findsOneWidget);
    await tester.tap(find.text('Security').first);
    await tester.pump();
    expect(find.textContaining('The password guards new devices'), findsOneWidget);
    await tester.tap(find.text('Access').first);
    await tester.pump();
    expect(find.text('Waiting for approval'), findsOneWidget);
  });
}
