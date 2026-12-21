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
    expect(find.text('Request access'), findsWidgets);
    expect(find.text('Quick connect'), findsOneWidget);
  });
}
