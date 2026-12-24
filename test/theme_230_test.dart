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

  group('ThemeController themes', () {
    test('light / dark / system / custom switch the palette and persist', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final tc = ThemeController.instance;
      tc.resetForTests();

      // Dark is the default.
      await tc.load(prefs);
      expect(tc.theme, 'dark');
      expect(tc.isLight, isFalse);

      await tc.setTheme(prefs, 'light');
      expect(tc.theme, 'light');
      expect(tc.isLight, isTrue);
      expect(prefs.getString('theme_mode_v1'), 'light');
      expect(BColor.bg, const Color(0xFFF4F6F8));
      expect(BColor.text, const Color(0xFF172026));

      // Unknown values are ignored.
      await tc.setTheme(prefs, 'neon');
      expect(tc.theme, 'light');

      // System follows the phone brightness live.
      await tc.setTheme(prefs, 'system');
      tc.setSystemBrightness(true);
      expect(tc.isLight, isTrue);
      tc.setSystemBrightness(false);
      expect(tc.isLight, isFalse);

      // Custom colours: a dark custom background stays dark, a pale one flips.
      await tc.setCustomTheme(prefs, bg: const Color(0xFF102030), panel: const Color(0xFF182838));
      expect(tc.theme, 'custom');
      expect(tc.isLight, isFalse);
      expect(BColor.bg, const Color(0xFF102030));
      expect(BColor.panel, const Color(0xFF182838));
      expect(BColor.border, isNot(BColor.bg));

      await tc.setCustomTheme(prefs, bg: const Color(0xFFF6EEDC), panel: const Color(0xFFFFF9EC));
      expect(tc.isLight, isTrue);
      expect(BColor.bg, const Color(0xFFF6EEDC));
      expect(BColor.panel, const Color(0xFFFFF9EC));
      expect(BColor.panelHi, isNot(BColor.panel));

      // Everything survives a reload.
      final reloaded = ThemeController();
      await reloaded.load(prefs);
      expect(reloaded.theme, 'custom');
      expect(reloaded.customBg, const Color(0xFFF6EEDC));
      expect(reloaded.customPanel, const Color(0xFFFFF9EC));

      // themePreviewFor describes each theme without touching the controller.
      expect(themePreviewFor('light').bg, const Color(0xFFF4F6F8));
      expect(themePreviewFor('dark').bg, const Color(0xFF14191D));
      expect(themePreviewFor('custom').bg, const Color(0xFFF6EEDC));
      expect(tc.theme, 'custom');
    });
  });

  group('ThemeController text colour', () {
    test('presets and the custom slot drive BColor.text and persist', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final tc = ThemeController.instance;
      tc.resetForTests();
      await tc.load(prefs);

      expect(tc.textColorId, 'default');
      expect(BColor.text, const Color(0xFFE7EBEE));
      expect(BColor.dim, const Color(0xFF98A3AB));

      await tc.setTextColor(prefs, 'warm');
      expect(tc.textColorId, 'warm');
      expect(tc.usesCustomText, isFalse);
      expect(BColor.text, const Color(0xFFF1E7D3));
      expect(prefs.getString('theme_text_v1'), 'warm');
      // Secondary text is derived from the picked colour instead of the default grey.
      expect(BColor.dim, isNot(const Color(0xFF98A3AB)));

      // Unknown ids are ignored, the custom id only goes through setCustomText.
      await tc.setTextColor(prefs, 'neon');
      await tc.setTextColor(prefs, kCustomTextId);
      expect(tc.textColorId, 'warm');

      await tc.setCustomText(prefs, const Color(0xFF33CC88));
      expect(tc.textColorId, kCustomTextId);
      expect(tc.usesCustomText, isTrue);
      expect(BColor.text, const Color(0xFF33CC88));
      expect(tc.customTextColor, const Color(0xFF33CC88));
      expect(prefs.getString('theme_text_v1'), kCustomTextId);
      expect(prefs.getInt('theme_text_custom_v1'), 0xFF33CC88);

      // Switching to a preset keeps the custom slot for later.
      await tc.setTextColor(prefs, 'default');
      expect(tc.customTextColor, const Color(0xFF33CC88));
      expect(BColor.text, const Color(0xFFE7EBEE));

      // Light theme default text is dark.
      await tc.setTheme(prefs, 'light');
      expect(BColor.text, const Color(0xFF172026));

      final reloaded = ThemeController();
      await reloaded.load(prefs);
      expect(reloaded.theme, 'light');
      expect(reloaded.textColorId, 'default');
      expect(reloaded.customTextColor, const Color(0xFF33CC88));
    });
  });

  group('Appearance settings UI', () {
    Future<void> openSettings(WidgetTester tester, SharedPreferences prefs) async {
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
    }

    testWidgets('theme cards switch themes; the custom dialog previews and saves colours', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ThemeController.instance.resetForTests();
      await openSettings(tester, prefs);

      for (final id in kThemeChoices) {
        expect(find.byKey(ValueKey('theme-$id')), findsOneWidget, reason: id);
      }

      // Light theme.
      final lightCard = find.byKey(const ValueKey('theme-light'));
      await tester.ensureVisible(lightCard);
      await tester.pumpAndSettle();
      await tester.tap(lightCard);
      await tester.pumpAndSettle();
      expect(ThemeController.instance.theme, 'light');
      expect(ThemeController.instance.isLight, isTrue);
      expect(prefs.getString('theme_mode_v1'), 'light');
      expect(BColor.bg, const Color(0xFFF4F6F8));
      // AMOLED black only makes sense in a dark theme.
      expect(find.byKey(const ValueKey('settings-amoled')), findsNothing);

      // Back to dark.
      final darkCard = find.byKey(const ValueKey('theme-dark'));
      await tester.ensureVisible(darkCard);
      await tester.pumpAndSettle();
      await tester.tap(darkCard);
      await tester.pumpAndSettle();
      expect(ThemeController.instance.isLight, isFalse);
      expect(find.byKey(const ValueKey('settings-amoled')), findsOneWidget);

      // System follows the phone.
      ThemeController.instance.setSystemBrightness(true);
      final sysCard = find.byKey(const ValueKey('theme-system'));
      await tester.ensureVisible(sysCard);
      await tester.pumpAndSettle();
      await tester.tap(sysCard);
      await tester.pumpAndSettle();
      expect(ThemeController.instance.theme, 'system');
      expect(ThemeController.instance.isLight, isTrue);
      ThemeController.instance.setSystemBrightness(false);
      expect(ThemeController.instance.isLight, isFalse);

      // Custom: tapping the card switches the theme and reveals "Customise theme".
      final customCard = find.byKey(const ValueKey('theme-custom'));
      await tester.ensureVisible(customCard);
      await tester.pumpAndSettle();
      await tester.tap(customCard);
      await tester.pumpAndSettle();
      expect(ThemeController.instance.theme, 'custom');
      final customize = find.byKey(const ValueKey('theme-customize'));
      await tester.ensureVisible(customize);
      await tester.pumpAndSettle();
      await tester.tap(customize);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('theme-preview')), findsOneWidget);
      expect(find.byKey(const ValueKey('theme-bg')), findsOneWidget);
      expect(find.byKey(const ValueKey('theme-panel')), findsOneWidget);
      expect(find.byKey(const ValueKey('theme-text')), findsOneWidget);

      // Pick a pale warm background in the palette: the preview follows it.
      await tester.tap(find.byKey(const ValueKey('theme-bg')));
      await tester.pumpAndSettle();
      final hueRect = tester.getRect(find.byKey(const ValueKey('theme-bg-hue')));
      await tester.tapAt(Offset(hueRect.left + hueRect.width * 0.12, hueRect.center.dy));
      await tester.pump();
      final svRect = tester.getRect(find.byKey(const ValueKey('theme-bg-sv')));
      await tester.tapAt(Offset(svRect.left + svRect.width * 0.3, svRect.top + svRect.height * 0.12));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('theme-bg-apply')));
      await tester.pumpAndSettle();

      final preview = tester.widget<Container>(
        find.descendant(of: find.byKey(const ValueKey('theme-preview')), matching: find.byType(Container)).first,
      );
      final previewBg = (preview.decoration as BoxDecoration).color;
      expect(previewBg, isNot(kDefaultCustomBg));
      expect(previewBg!.computeLuminance(), greaterThan(0.45), reason: 'picked a pale background');

      // Apply the custom theme.
      await tester.tap(find.byKey(const ValueKey('theme-apply')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('theme-preview')), findsNothing);
      expect(ThemeController.instance.theme, 'custom');
      expect(ThemeController.instance.customBg, previewBg);
      expect(prefs.getInt('theme_custom_bg_v1'), previewBg.toARGB32());
      expect(ThemeController.instance.isLight, isTrue);
      expect(BColor.bg, previewBg);

      // Cancel leaves the saved theme untouched.
      final panelBefore = ThemeController.instance.customPanel;
      await tester.ensureVisible(find.byKey(const ValueKey('theme-customize')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-customize')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-panel')));
      await tester.pumpAndSettle();
      final hueRect2 = tester.getRect(find.byKey(const ValueKey('theme-panel-hue')));
      await tester.tapAt(Offset(hueRect2.left + hueRect2.width * 0.6, hueRect2.center.dy));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('theme-panel-apply')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme-cancel')));
      await tester.pumpAndSettle();
      expect(ThemeController.instance.theme, 'custom');
      expect(ThemeController.instance.customPanel, panelBefore);
      expect(prefs.getInt('theme_custom_panel_v1'), panelBefore.toARGB32());
    });

    testWidgets('text colour swatches and the custom text slot', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ThemeController.instance.resetForTests();
      await openSettings(tester, prefs);

      for (final t in kTextChoices) {
        expect(find.byKey(ValueKey('text-${t.id}')), findsOneWidget, reason: t.id);
      }
      expect(find.byKey(const ValueKey('text-custom')), findsOneWidget);

      final warm = find.byKey(const ValueKey('text-warm'));
      await tester.ensureVisible(warm);
      await tester.pumpAndSettle();
      await tester.tap(warm);
      await tester.pumpAndSettle();
      expect(ThemeController.instance.textColorId, 'warm');
      expect(BColor.text, const Color(0xFFF1E7D3));
      expect(prefs.getString('theme_text_v1'), 'warm');
      expect(find.byKey(const ValueKey('accent-custom')), findsOneWidget);

      // The custom slot opens the palette with a text preview and applies the colour.
      final customSlot = find.byKey(const ValueKey('text-custom'));
      await tester.ensureVisible(customSlot);
      await tester.pumpAndSettle();
      await tester.tap(customSlot);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('text-custom-sv')), findsOneWidget);
      expect(find.byKey(const ValueKey('text-custom-hue')), findsOneWidget);
      expect(find.text('The agent reply looks like this.'), findsOneWidget);

      final hueRect = tester.getRect(find.byKey(const ValueKey('text-custom-hue')));
      await tester.tapAt(Offset(hueRect.left + hueRect.width * 0.45, hueRect.center.dy));
      await tester.pump();
      final svRect = tester.getRect(find.byKey(const ValueKey('text-custom-sv')));
      await tester.tapAt(Offset(svRect.left + svRect.width * 0.75, svRect.top + svRect.height * 0.25));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('text-custom-apply')));
      await tester.pumpAndSettle();

      expect(ThemeController.instance.textColorId, kCustomTextId);
      expect(ThemeController.instance.usesCustomText, isTrue);
      final applied = ThemeController.instance.customTextColor;
      expect(applied, isNot(const Color(kDefaultCustomText)));
      expect(BColor.text, applied);
      expect(prefs.getString('theme_text_v1'), kCustomTextId);
      expect(prefs.getInt('theme_text_custom_v1'), applied.toARGB32());
    });
  });
}
