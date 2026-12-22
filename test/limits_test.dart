import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/limits_sheet.dart';
import 'package:pocket_harness/widgets/menu_drawer.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _sample({
  bool available = true,
  List<Map<String, dynamic>>? limits,
}) =>
    {
      'ok': true,
      'supported': true,
      'available': available,
      'generatedAtIso': '2026-12-22T09:31:34.764Z',
      'account': {'type': 'personal', 'organization': null},
      'plan': {'name': 'Bionic+', 'monthlyPriceMicrodollars': '20000000'},
      'limits': limits ??
          [
            {
              'category': 'base',
              'modelIdentifier': null,
              'modelLabel': null,
              'weekly': {
                'limitMicrocredits': '10000',
                'remainingMicrocredits': '7330',
                'remainingBasisPoints': 7330,
                'resetsAtIso': '2026-12-28T00:00:00.000Z',
                'canFundNextRequest': true,
              },
            },
          ],
    };

void main() {
  group('billing models', () {
    test('BillingInfo parses plan, account and limit windows', () {
      final info = BillingInfo.fromJson(_sample());
      expect(info.ok, isTrue);
      expect(info.supported, isTrue);
      expect(info.available, isTrue);
      expect(info.accountType, 'personal');
      expect(info.plan!.name, 'Bionic+');
      expect(info.plan!.priceLabel, '\$20.00/month');
      expect(info.visibleLimits, hasLength(1));
      final w = info.visibleLimits.single.weekly!;
      expect(w.remainingBasisPoints, 7330);
      expect(w.percentRemaining, closeTo(73.3, 0.001));
      expect(w.resetsAtIso, '2026-12-28T00:00:00.000Z');
      expect(w.canFundNextRequest, isTrue);
      expect(info.visibleLimits.single.fiveHour, isNull);
      expect(info.visibleLimits.single.isModelSpecific, isFalse);
    });

    test('model-specific limits keep their five-hour window and label', () {
      final info = BillingInfo.fromJson(_sample(limits: [
        {
          'category': null,
          'modelIdentifier': 'deepseek-ai/DeepSeek-V4.1-Flash',
          'modelLabel': 'DeepSeek V4.1 Flash',
          'fiveHour': {
            'limitMicrocredits': '500',
            'remainingMicrocredits': '100',
            'remainingBasisPoints': 2000,
            'resetsAtIso': '2026-12-22T12:00:00.000Z',
            'canFundNextRequest': false,
          },
          'weekly': {
            'limitMicrocredits': '10000',
            'remainingMicrocredits': '0',
            'remainingBasisPoints': 99999,
            'resetsAtIso': '2026-12-28T00:00:00.000Z',
          },
        },
        {'category': 'no-windows'},
      ]));
      expect(info.limits, hasLength(2));
      // a limit without any window is not shown
      expect(info.visibleLimits, hasLength(1));
      final l = info.visibleLimits.single;
      expect(l.isModelSpecific, isTrue);
      expect(l.modelName, 'DeepSeek V4.1 Flash');
      expect(l.fiveHour!.canFundNextRequest, isFalse);
      expect(l.fiveHour!.percentRemaining, 20.0);
      // basis points are clamped to 0..10000
      expect(l.weekly!.remainingBasisPoints, 10000);
      // canFundNextRequest defaults to true when absent
      expect(l.weekly!.canFundNextRequest, isTrue);
    });

    test('empty/unavailable payloads and unknown prices', () {
      const unsupported = BillingInfo.unsupported;
      expect(unsupported.supported, isFalse);
      expect(unsupported.visibleLimits, isEmpty);
      final empty = BillingInfo.fromJson({'ok': true, 'supported': true, 'available': false, 'limits': []});
      expect(empty.available, isFalse);
      expect(empty.limits, isEmpty);
      expect(const BillingPlan(name: 'Free').priceLabel, isNull);
      expect(const BillingPlan(name: 'Plus', monthlyPriceMicrodollars: 'bad').priceLabel, isNull);
      expect(const BillingPlan(name: 'Plus', monthlyPriceMicrodollars: '20000000').priceLabel, '\$20.00/month');
    });
  });

  group('limit formatting', () {
    test('percent remaining looks like Bionic ("73.3% remaining")', () {
      expect(formatPercentRemaining(7330), '73.3% remaining');
      expect(formatPercentRemaining(7190), '71.9% remaining');
      expect(formatPercentRemaining(10000), '100% remaining');
      expect(formatPercentRemaining(0), '0% remaining');
      expect(formatPercentRemaining(99999), '100% remaining');
    });

    test('reset time is formatted in local time as "Dec 28, 3:00 AM"', () {
      final morning = DateTime(2026, 12, 28, 3, 0);
      expect(formatLimitReset(morning.toUtc().toIso8601String()), 'Dec 28, 3:00 AM');
      final afternoon = DateTime(2026, 1, 5, 15, 5);
      expect(formatLimitReset(afternoon.toUtc().toIso8601String()), 'Jan 5, 3:05 PM');
      final midnight = DateTime(2026, 6, 1, 0, 0);
      expect(formatLimitReset(midnight.toUtc().toIso8601String()), 'Jun 1, 12:00 AM');
      final noon = DateTime(2026, 6, 1, 12, 30);
      expect(formatLimitReset(noon.toUtc().toIso8601String()), 'Jun 1, 12:30 PM');
      expect(formatLimitReset(null), '');
      expect(formatLimitReset('not a date'), '');
    });
  });

  group('ApiClient.billing', () {
    test('calls GET /api/control/billing and parses the answer', () async {
      String? path;
      final mock = MockClient((req) async {
        path = req.url.path;
        expect(req.method, 'GET');
        return http.Response(jsonEncode(_sample()), 200);
      });
      final c = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', httpClient: mock);
      final info = await c.billing();
      expect(path, '/api/control/billing');
      expect(info.available, isTrue);
      expect(info.visibleLimits.single.weekly!.remainingBasisPoints, 7330);
    });

    test('older gateways without the route report unsupported', () async {
      final mock = MockClient((req) async => http.Response('{"error":{"code":"not_found","message":"Not found"}}', 404));
      final c = ApiClient(baseUrl: 'http://x:8787', token: 'tok', httpClient: mock);
      final info = await c.billing();
      expect(info.supported, isFalse);
      expect(info.visibleLimits, isEmpty);
    });
  });

  group('LimitsSheet', () {
    Future<void> pumpSheet(WidgetTester tester, MockClient mock) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', httpClient: mock);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showLimitsSheet(ctx, client: client),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('renders the Billing tab layout with the weekly limit', (tester) async {
      await pumpSheet(tester, MockClient((req) async => http.Response(jsonEncode(_sample()), 200)));

      expect(find.byKey(const ValueKey('limits-sheet')), findsOneWidget);
      expect(find.text('Billing'), findsOneWidget);
      expect(find.text('Billing account'), findsOneWidget);
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Your plan'), findsOneWidget);
      expect(find.text('Bionic+'), findsOneWidget);
      expect(find.text('\$20.00/month'), findsOneWidget);
      expect(find.text('Usage limit'), findsOneWidget);
      expect(find.text('Weekly usage limit'), findsOneWidget);
      expect(find.text('73.3% remaining'), findsOneWidget);
      final resetIso = _sample()['limits']![0]['weekly']['resetsAtIso'] as String;
      expect(find.text('Resets ${formatLimitReset(resetIso)}'), findsOneWidget);
      expect(find.byKey(const ValueKey('limit-weekly')), findsOneWidget);
      expect(find.byKey(const ValueKey('limits-updated')), findsOneWidget);

      // the bar is filled to the remaining share (7330 / 10000)
      final bar = tester.widget<FractionallySizedBox>(
        find.descendant(of: find.byKey(const ValueKey('limit-weekly')), matching: find.byType(FractionallySizedBox)),
      );
      expect(bar.widthFactor, closeTo(0.733, 0.0001));
    });

    testWidgets('shows 5-hour and model-specific limits too', (tester) async {
      await pumpSheet(
        tester,
        MockClient((req) async => http.Response(
              jsonEncode(_sample(limits: [
                {
                  'category': null,
                  'modelIdentifier': 'deepseek-ai/DeepSeek-V4.1-Flash',
                  'modelLabel': 'DeepSeek V4.1 Flash',
                  'fiveHour': {'remainingBasisPoints': 2000, 'resetsAtIso': '2026-12-22T12:00:00.000Z'},
                  'weekly': {'remainingBasisPoints': 5000, 'resetsAtIso': '2026-12-28T00:00:00.000Z'},
                },
              ])),
              200,
            )),
      );
      expect(find.text('DeepSeek V4.1 Flash'), findsOneWidget);
      expect(find.text('5-hour usage limit'), findsOneWidget);
      expect(find.text('20% remaining'), findsOneWidget);
      expect(find.text('Weekly usage limit'), findsOneWidget);
      expect(find.text('50% remaining'), findsOneWidget);
      expect(find.byKey(const ValueKey('limit-five-hour')), findsOneWidget);
    });

    testWidgets('explains when the harness has no billing data', (tester) async {
      await pumpSheet(tester, MockClient((req) async => http.Response(jsonEncode(_sample(available: false)), 200)));
      expect(find.text('No billing data yet'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpSheet(
        tester,
        MockClient((req) async => http.Response(jsonEncode({'ok': true, 'supported': false, 'available': false, 'limits': []}), 200)),
      );
      expect(find.text('No usage limits for this harness'), findsOneWidget);
    });

    testWidgets('shows an error with Retry when the gateway fails', (tester) async {
      var calls = 0;
      await pumpSheet(tester, MockClient((req) async {
        calls++;
        if (calls == 1) return http.Response('{"error":{"code":"internal_error","message":"Boom"}}', 500);
        return http.Response(jsonEncode(_sample()), 200);
      }));
      expect(find.text('Boom'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('73.3% remaining'), findsOneWidget);
    });
  });

  group('AppMenuDrawer', () {
    testWidgets('has a Usage limits entry that opens the sheet', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', scopes: const ['view']);
      var tapped = 0;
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
            hostname: 'PC',
            onClose: () {},
            onConnectionInfo: () {},
            onGoToConnect: ({String? url}) {},
            onDisconnect: () {},
            onShowLimits: () => tapped++,
          ),
        ),
      ));
      expect(find.byKey(const ValueKey('menu-limits')), findsOneWidget);
      expect(find.text('Usage limits'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('menu-limits')));
      await tester.pump();
      expect(tapped, 1);
    });
  });
}
