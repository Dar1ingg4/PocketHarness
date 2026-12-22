import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows the connect screen when no connection is saved', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
    await tester.pumpAndSettle();
    expect(find.text('PocketHarness'), findsOneWidget);
    // One flow only: the address + Connect. No master-token tab anymore and
    // no password field until the PC says the device is not remembered.
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('Quick connect'), findsOneWidget);
    expect(find.text('Access token'), findsNothing);
    expect(find.text('Master token'), findsNothing);
    expect(find.text('Remote-control password'), findsNothing);
  });
}
