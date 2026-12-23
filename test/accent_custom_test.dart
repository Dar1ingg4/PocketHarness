import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/theme_controller.dart';
import 'package:pocket_harness/widgets/settings_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() {
    ThemeController.instance.resetForTests();
  });

  group('ThemeController custom accent', () {
    test('custom colour becomes the accent and is remembered across loads', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final tc = ThemeController();

      expect(tc.usesCustomAccent, isFalse);
      expect(tc.accentColor, const Color(0xFF2B7FFF));

      await tc.setCustomAccent(prefs, const Color(0xFF12AB34));
      expect(tc.accent, kCustomAccentId);
      expect(tc.usesCustomAccent, isTrue);
      expect(tc.accentColor, const Color(0xFF12AB34));
      expect(tc.customColor, const Color(0xFF12AB34));
      expect(prefs.getString('theme_accent_v1'), kCustomAccentId);
      expect(prefs.getInt('theme_accent_custom_v1'), 0xFF12AB34);

      // Switching to a preset keeps the chosen colour for later.
      await tc.setAccent(prefs, 'green');
      expect(tc.usesCustomAccent, isFalse);
      expect(tc.accentColor, const Color(0xFF2FA36B));
      expect(tc.customColor, const Color(0xFF12AB34));

      final reloaded = ThemeController();
      await reloaded.load(prefs);
      expect(reloaded.accent, 'green');
      expect(reloaded.customColor, const Color(0xFF12AB34));

      await reloaded.setCustomAccent(prefs, const Color(0xFF12AB34));
      final again = ThemeController();
      await again.load(prefs);
      expect(again.accent, kCustomAccentId);
      expect(again.accentColor, const Color(0xFF12AB34));
    });
  });

  group('Accent picker custom slot', () {
    testWidgets('opens the palette with a live preview and applies the picked colour', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ThemeController.instance.resetForTests();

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

      final slot = find.byKey(const ValueKey('accent-custom'));
      await tester.ensureVisible(slot);
      await tester.pumpAndSettle();
      await tester.tap(slot);
      await tester.pumpAndSettle();

      expect(find.text('Pick a colour'), findsOneWidget);
      expect(find.text('Preview'), findsOneWidget);
      expect(find.byKey(const ValueKey('accent-custom-sv')), findsOneWidget);
      expect(find.byKey(const ValueKey('accent-custom-hue')), findsOneWidget);
      final hexBefore = tester.widget<Text>(find.textContaining(RegExp(r'^#[0-9A-F]{6}$'))).data;

      // Pick a hue around 2/3 of the bar (blue) and a bright, saturated spot.
      final hueRect = tester.getRect(find.byKey(const ValueKey('accent-custom-hue')));
      await tester.tapAt(Offset(hueRect.left + hueRect.width * 0.66, hueRect.center.dy));
      await tester.pump();
      final svRect = tester.getRect(find.byKey(const ValueKey('accent-custom-sv')));
      await tester.tapAt(Offset(svRect.left + svRect.width * 0.8, svRect.top + svRect.height * 0.2));
      await tester.pump();

      final hexAfter = tester.widget<Text>(find.textContaining(RegExp(r'^#[0-9A-F]{6}$'))).data;
      expect(hexAfter, isNot(hexBefore), reason: 'the preview follows the picked colour');
      expect(hexAfter, isNot('#2B7FFF'));

      await tester.tap(find.byKey(const ValueKey('accent-custom-apply')));
      await tester.pumpAndSettle();

      expect(find.text('Pick a colour'), findsNothing);
      expect(ThemeController.instance.accent, kCustomAccentId);
      expect(ThemeController.instance.usesCustomAccent, isTrue);
      final applied = ThemeController.instance.accentColor.toARGB32();
      expect(applied, isNot(kDefaultCustomAccent));
      expect(prefs.getString('theme_accent_v1'), kCustomAccentId);
      expect(prefs.getInt('theme_accent_custom_v1'), applied);

      // Re-opening the palette starts from the applied colour.
      await tester.ensureVisible(find.byKey(const ValueKey('accent-custom')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('accent-custom')));
      await tester.pumpAndSettle();
      final reopenedHex = tester.widget<Text>(find.textContaining(RegExp(r'^#[0-9A-F]{6}$'))).data;
      expect(reopenedHex, hexAfter);

      // Cancel leaves the accent untouched.
      final hueRect2 = tester.getRect(find.byKey(const ValueKey('accent-custom-hue')));
      await tester.tapAt(Offset(hueRect2.left + 4, hueRect2.center.dy));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('accent-custom-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Pick a colour'), findsNothing);
      expect(ThemeController.instance.accentColor.toARGB32(), applied);
    });
  });
}
