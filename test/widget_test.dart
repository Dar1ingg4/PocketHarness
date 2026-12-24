import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/main.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:pocket_harness/widgets/brand_logo.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows the connect screen when no connection is saved', (tester) async {
    // An existing user who already picked the "control my PC" role.
    SharedPreferences.setMockInitialValues({'app_role_v1': 'user'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
    await tester.pumpAndSettle();
    expect(find.byType(BrandWideLogo), findsOneWidget);
    expect(find.text('Your AI agent harness in your pocket'), findsOneWidget);
    // One flow only: the address + Connect. No master-token tab anymore and
    // no password field until the PC says the device is not remembered.
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Quick connect'), findsOneWidget);
    expect(find.text('Access token'), findsNothing);
    expect(find.text('Master token'), findsNothing);
    expect(find.text('Remote-control password'), findsNothing);
  });

  testWidgets('connect screen swipe menu has Check for updates right under Add host', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs)));
    await tester.pumpAndSettle();
    expect(find.text('Check for updates'), findsNothing);

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();

    final drawer = find.byType(Drawer);
    expect(drawer, findsOneWidget);
    final addHost = find.descendant(of: drawer, matching: find.text('Add host'));
    final updates = find.descendant(of: drawer, matching: find.byKey(const Key('connect-check-updates')));
    expect(addHost, findsOneWidget);
    expect(updates, findsOneWidget);
    expect(find.descendant(of: updates, matching: find.text('Check for updates')), findsOneWidget);
    // The updates button sits below the Add host button.
    expect(tester.getTopLeft(updates).dy, greaterThan(tester.getTopLeft(addHost).dy));
  });
}
