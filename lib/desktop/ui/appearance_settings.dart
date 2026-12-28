import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../../theme_controller.dart';
import '../../widgets/color_palette_dialog.dart';
import 'desktop_kit.dart';

String hexColor(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Appearance controls that mirror the phone's Settings → Appearance: theme
/// cards with previews, AMOLED black, accent and text colours with custom
/// slots, text size and the shared language preference.
class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(context, 'Theme'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: BColor.text)),
        const SizedBox(height: 3),
        Text(
          tr(context, 'System follows Windows light and dark mode. Custom lets you pick the background, panel and text colours.'),
          style: TextStyle(fontSize: 12.5, color: BColor.dim),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final mode in kThemeChoices) ...[
              Expanded(
                child: _ThemeCard(
                  key: ValueKey('desktop-theme-$mode'),
                  mode: mode,
                  selected: tc.theme == mode,
                  onClick: () async {
                    if (mode == 'custom') {
                      await showDialog<void>(context: context, builder: (_) => CustomThemeDialog(prefs: prefs));
                    } else {
                      await tc.setTheme(prefs, mode);
                    }
                  },
                ),
              ),
              if (mode != kThemeChoices.last) const SizedBox(width: 10),
            ],
          ],
        ),
        const SizedBox(height: 12),
        DSwitchRow(
          label: tr(context, 'AMOLED black'),
          subtitle: tr(context, 'Pure black background in the dark theme.'),
          value: tc.amoled,
          onChanged: tc.isLight ? null : (v) => tc.setAmoled(prefs, v),
        ),
        const SizedBox(height: 14),
        const Divider(height: 1),
        const SizedBox(height: 14),
        _AccentRow(prefs: prefs),
        const SizedBox(height: 14),
        const Divider(height: 1),
        const SizedBox(height: 14),
        _TextColorRow(prefs: prefs),
        const SizedBox(height: 14),
        const Divider(height: 1),
        const SizedBox(height: 14),
        _TextSizeRow(prefs: prefs),
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({super.key, required this.mode, required this.selected, required this.onClick});

  final String mode;
  final bool selected;
  final VoidCallback onClick;

  String _label(BuildContext context) {
    switch (mode) {
      case 'light':
        return tr(context, 'Light');
      case 'dark':
        return tr(context, 'Dark');
      case 'custom':
        return tr(context, 'Custom');
      default:
        return tr(context, 'System');
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = themePreviewFor(mode);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onClick,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? BColor.accent : BColor.border, width: selected ? 1.6 : 1),
            color: selected ? BColor.accentSoft : BColor.panelHi,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ThemePreviewBox(preview: preview, height: 86),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _label(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: selected ? BColor.accent : BColor.text),
                    ),
                  ),
                  if (mode == 'custom')
                    Icon(Icons.tune_rounded, size: 14, color: selected ? BColor.accent : BColor.muted)
                  else if (selected)
                    Icon(Icons.check_circle_rounded, size: 15, color: BColor.accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccentRow extends StatelessWidget {
  const _AccentRow({required this.prefs});
  final SharedPreferences prefs;

  Future<void> _pickCustom(BuildContext context) async {
    final tc = ThemeController.instance;
    await showDialog<void>(
      context: context,
      builder: (_) => ColorPaletteDialog(
        keyPrefix: 'desktop-accent-custom',
        title: tr(context, 'Accent colour'),
        initial: tc.customColor,
        previewBuilder: (ctx, c) => AccentPreviewSample(color: c, hex: hexColor(c)),
        onApply: (c) => ThemeController.instance.setCustomAccent(prefs, c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.instance;
    final customSelected = tc.usesCustomAccent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr(context, 'Accent colour'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: BColor.text)),
        const SizedBox(height: 3),
        Text(tr(context, 'Buttons, links, selection and indicators.'), style: TextStyle(fontSize: 12.5, color: BColor.dim)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final a in kAccentChoices)
              _Swatch(
                key: ValueKey('desktop-accent-${a.id}'),
                label: a.label,
                color: Color(a.color),
                selected: tc.accent == a.id,
                onTap: () => tc.setAccent(prefs, a.id),
              ),
            _Swatch(
              key: const ValueKey('desktop-accent-custom'),
              label: tr(context, 'Custom colour'),
              color: customSelected ? tc.customColor : null,
              selected: customSelected,
              onTap: () => _pickCustom(context),
            ),
          ],
        ),
      ],
    );
  }
}

class _TextColorRow extends StatelessWidget {
  const _TextColorRow({required this.prefs});
  final SharedPreferences prefs;

  Future<void> _pickCustom(BuildContext context) async {
    final tc = ThemeController.instance;
    await showDialog<void>(
      context: context,
      builder: (_) => ColorPaletteDialog(
        keyPrefix: 'desktop-text-custom',
        title: tr(context, 'Text colour'),
        initial: tc.customTextColor,
        previewBuilder: (ctx, c) => TextColorSample(
          color: c,
          dim: Color.lerp(c, BColor.bg, 0.36)!,
          bg: BColor.bg,
          border: BColor.border,
        ),
        onApply: (c) => ThemeController.instance.setCustomText(prefs, c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.instance;
    final customSelected = tc.usesCustomText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr(context, 'Text colour'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: BColor.text)),
        const SizedBox(height: 3),
        Text(
          tr(context, 'Messages, headings and labels. Secondary text follows automatically.'),
          style: TextStyle(fontSize: 12.5, color: BColor.dim),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final t in kTextChoices)
              _Swatch(
                key: ValueKey('desktop-text-${t.id}'),
                label: t.label,
                color: t.color == 0 ? tc.defaultTextColor : Color(t.color),
                glyph: 'A',
                selected: tc.textColorId == t.id,
                onTap: () => tc.setTextColor(prefs, t.id),
              ),
            _Swatch(
              key: const ValueKey('desktop-text-custom'),
              label: tr(context, 'Custom colour'),
              color: customSelected ? tc.customTextColor : null,
              glyph: 'A',
              selected: customSelected,
              onTap: () => _pickCustom(context),
            ),
          ],
        ),
      ],
    );
  }
}

class _TextSizeRow extends StatelessWidget {
  const _TextSizeRow({required this.prefs});
  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final tc = ThemeController.instance;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(tr(context, 'Text size'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: BColor.text)),
            const Spacer(),
            Text('${(tc.fontScale * 100).round()}%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.accent)),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Slider(
                value: tc.fontScale.clamp(0.85, 1.35).toDouble(),
                min: 0.85,
                max: 1.35,
                divisions: 10,
                activeColor: BColor.accent,
                label: '${(tc.fontScale * 100).round()}%',
                onChanged: (v) => tc.setFontScale(prefs, v),
              ),
            ),
            TextButton(
              onPressed: (tc.fontScale - 1.0).abs() < 0.001 ? null : () => tc.setFontScale(prefs, 1.0),
              child: Text(tr(context, 'Reset')),
            ),
          ],
        ),
      ],
    );
  }
}

/// Colour circle used for accent and text colour swatches. A null [color]
/// draws the rainbow custom slot.
class _Swatch extends StatelessWidget {
  const _Swatch({super.key, required this.label, required this.color, required this.selected, required this.onTap, this.glyph});

  final String label;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;
  final String? glyph;

  @override
  Widget build(BuildContext context) {
    final c = color;
    final fg = c != null && c.computeLuminance() > 0.5 ? const Color(0xDD000000) : Colors.white;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        selected: selected,
        button: true,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c ?? BColor.panelHi,
              border: Border.all(color: selected ? BColor.accent : BColor.borderHi, width: selected ? 2.5 : 1),
            ),
            child: c == null
                ? Container(
                    margin: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          Color(0xFFFF3B30),
                          Color(0xFFFFCC00),
                          Color(0xFF34C759),
                          Color(0xFF00C7BE),
                          Color(0xFF007AFF),
                          Color(0xFFAF52DE),
                          Color(0xFFFF3B30),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(color: BColor.panelHi, shape: BoxShape.circle),
                        child: Icon(glyph == null ? Icons.palette_outlined : Icons.format_color_text_rounded, size: 11, color: BColor.dim),
                      ),
                    ),
                  )
                : selected
                    ? Icon(Icons.check_rounded, size: 17, color: fg)
                    : (glyph == null ? null : Text(glyph!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg))),
          ),
        ),
      ),
    );
  }
}

/// Small chat mock rendered with the colours a theme would apply.
class ThemePreviewBox extends StatelessWidget {
  const ThemePreviewBox({super.key, required this.preview, this.height = 108});

  final ThemePreview preview;
  final double height;

  @override
  Widget build(BuildContext context) {
    final panel = preview.panel;
    final text = preview.text;
    final bubble = Color.lerp(panel, text, 0.07)!;
    final border = Color.lerp(preview.bg, text, 0.12)!;
    final accent = BColor.accent;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: preview.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 24,
            color: panel,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Container(width: 6, height: 6, decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
                const SizedBox(width: 5),
                Text('PocketHarness', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: text)),
                const Spacer(),
                Container(width: 18, height: 4, decoration: BoxDecoration(color: preview.dim.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(2))),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(color: bubble, borderRadius: BorderRadius.circular(7), border: Border.all(color: border)),
                    child: Text('Agent reply', style: TextStyle(fontSize: 9, color: text)),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 18,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(9), border: Border.all(color: border)),
                          child: Text('Message…', style: TextStyle(fontSize: 8.5, color: preview.dim)),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(width: 24, height: 18, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(9))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom theme editor: background, panel and text colour with a live preview.
class CustomThemeDialog extends StatefulWidget {
  const CustomThemeDialog({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<CustomThemeDialog> createState() => _CustomThemeDialogState();
}

class _CustomThemeDialogState extends State<CustomThemeDialog> {
  late Color _bg;
  late Color _panel;
  late Color _text;

  @override
  void initState() {
    super.initState();
    final tc = ThemeController.instance;
    _bg = tc.customBg;
    _panel = tc.customPanel;
    _text = tc.usesCustomText ? tc.customTextColor : tc.textColor;
  }

  Future<void> _edit(String prefix, String label, Color current, ValueChanged<Color> apply) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ColorPaletteDialog(
        keyPrefix: prefix,
        title: label,
        initial: current,
        onApply: (c) async => apply(c),
      ),
    );
  }

  ThemePreview _preview() {
    final dim = Color.lerp(_text, _bg, 0.5)!;
    return ThemePreview(bg: _bg, panel: _panel, text: _text, dim: dim);
  }

  Future<void> _apply() async {
    await ThemeController.instance.setCustomTheme(widget.prefs, bg: _bg, panel: _panel, customText: _text);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: const EdgeInsets.all(24),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      actionsPadding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      title: Row(
        children: [
          Icon(Icons.palette_outlined, size: 19, color: BColor.accent),
          const SizedBox(width: 8),
          Text(tr(context, 'Custom theme'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  color: BColor.panelHi,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BColor.borderHi),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(context, 'Preview'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BColor.muted)),
                    const SizedBox(height: 8),
                    ThemePreviewBox(key: const ValueKey('desktop-theme-preview'), preview: _preview(), height: 118),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ThemeColorRow(key: const ValueKey('desktop-theme-bg'), label: tr(context, 'Background'), color: _bg, onTap: () => _edit('desktop-theme-bg', tr(context, 'Background'), _bg, (c) => setState(() => _bg = c))),
              _ThemeColorRow(key: const ValueKey('desktop-theme-panel'), label: tr(context, 'Panel'), color: _panel, onTap: () => _edit('desktop-theme-panel', tr(context, 'Panel'), _panel, (c) => setState(() => _panel = c))),
              _ThemeColorRow(key: const ValueKey('desktop-theme-text'), label: tr(context, 'Text colour'), color: _text, onTap: () => _edit('desktop-theme-text', tr(context, 'Text colour'), _text, (c) => setState(() => _text = c))),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr(context, 'Cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(92, 40)),
          onPressed: _apply,
          child: Text(tr(context, 'Apply')),
        ),
      ],
    );
  }
}

/// One colour slot inside the custom theme dialog.
class _ThemeColorRow extends StatelessWidget {
  const _ThemeColorRow({super.key, required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: BColor.panelHi,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: BColor.border),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: BColor.borderHi)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: TextStyle(fontSize: 13.5, color: BColor.text))),
              Text(hexColor(color), style: monoStyle(size: 11.5, color: BColor.dim, weight: FontWeight.w600)),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 18, color: BColor.muted),
            ],
          ),
        ),
      ),
    );
  }
}
