import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/block_view.dart';

void main() {
  testWidgets('tapping an image in the session opens the full-screen viewer', (tester) async {
    final client = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', scopes: const ['view']);
    addTearDown(client.close);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Center(
          child: RemoteImage(url: '/api/projects/p1/files/k1', client: client, maxHeight: 200),
        ),
      ),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('image-viewer')), findsNothing);

    await tester.tap(find.byType(RemoteImage));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('image-viewer')), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byKey(const ValueKey('image-viewer-close')), findsOneWidget);

    // Double-tap zooms in; a second double-tap resets the zoom.
    final viewer = find.byType(InteractiveViewer);
    final center = tester.getCenter(viewer);
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(
      tester.widget<InteractiveViewer>(viewer).transformationController!.value.getMaxScaleOnAxis(),
      greaterThan(1.5),
    );
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(
      tester.widget<InteractiveViewer>(viewer).transformationController!.value.getMaxScaleOnAxis(),
      closeTo(1.0, 0.01),
    );

    await tester.tap(find.byKey(const ValueKey('image-viewer-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('image-viewer')), findsNothing);
    expect(find.byType(RemoteImage), findsOneWidget);
  });
}
