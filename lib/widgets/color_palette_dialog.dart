import 'package:flutter/material.dart';

import '../l10n.dart';
import '../theme.dart';

// Shared colour palette pop-up and live previews used by the mobile Settings
// sheet and the desktop appearance page.

/// Sample text rendered in the candidate colour for the text colour palette.
class TextColorSample extends StatelessWidget {
  const TextColorSample({super.key, required this.color, required this.dim, required this.bg, required this.border});

  final Color color;
  final Color dim;
  final Color bg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L10n.t('The agent reply looks like this.'),
            style: TextStyle(fontSize: 13.5, height: 1.3, fontWeight: FontWeight.w500, color: color),
          ),
          const SizedBox(height: 5),
          Text(
            L10n.t('Secondary text follows the main colour.'),
            style: TextStyle(fontSize: 11.5, height: 1.35, color: dim),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color, width: 1.2),
                ),
                child: Text(
                  hex,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color, fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sample used when no custom preview is supplied: the accent on a button,
/// a link-like line and the hex value.
class AccentPreviewSample extends StatelessWidget {
  const AccentPreviewSample({super.key, required this.color, required this.hex});

  final Color color;
  final String hex;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, size: 17, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(17)),
                child: Text(
                  L10n.t('Send'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                L10n.t('Buttons, links, selection and indicators.'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: color),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color, width: 1.2),
              ),
              child: Text(
                hex,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color, fontFamily: 'monospace'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Pop-up palette for any custom colour slot: a saturation/brightness field,
/// a hue bar, a live preview and Apply / Cancel.
class ColorPaletteDialog extends StatefulWidget {
  const ColorPaletteDialog({
    super.key,
    required this.initial,
    required this.onApply,
    this.title,
    this.keyPrefix = 'accent-custom',
    this.previewBuilder,
  });

  final Color initial;
  final Future<void> Function(Color color) onApply;
  final String? title;
  final String keyPrefix;
  final Widget Function(BuildContext context, Color color)? previewBuilder;

  @override
  State<ColorPaletteDialog> createState() => ColorPaletteDialogState();
}

class ColorPaletteDialogState extends State<ColorPaletteDialog> {
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initial);
  }

  Color get _color => _hsv.toColor();

  String get _hex {
    final rgb = _color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _setSv(Offset local, Size size) {
    const pad = SvFieldPainter.pad;
    final s = ((local.dx - pad) / (size.width - pad * 2)).clamp(0.0, 1.0);
    final v = (1 - (local.dy - pad) / (size.height - pad * 2)).clamp(0.0, 1.0);
    setState(() => _hsv = _hsv.withSaturation(s).withValue(v));
  }

  void _setHue(Offset local, double width) {
    final h = (local.dx / width).clamp(0.0, 1.0) * 360.0;
    setState(() => _hsv = _hsv.withHue(h >= 360 ? 0 : h));
  }

  Future<void> _apply() async {
    await widget.onApply(_color);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _color;
    return AlertDialog(
      backgroundColor: BColor.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 4),
      actionsPadding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      title: Row(
        children: [
          Icon(Icons.palette_outlined, size: 20, color: selected),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.title ?? L10n.t('Pick a colour'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
          ),
        ],
      ),
      content: SizedBox(
        width: 300,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                decoration: BoxDecoration(
                  color: BColor.panelHi,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: BColor.borderHi),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(L10n.t('Preview'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BColor.muted)),
                    const SizedBox(height: 8),
                    widget.previewBuilder?.call(context, selected) ?? AccentPreviewSample(color: selected, hex: _hex),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (ctx, box) {
                  final size = Size(box.maxWidth, 150);
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GestureDetector(
                      key: ValueKey('${widget.keyPrefix}-sv'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _setSv(d.localPosition, size),
                      onPanDown: (d) => _setSv(d.localPosition, size),
                      onPanUpdate: (d) => _setSv(d.localPosition, size),
                      child: CustomPaint(
                        size: size,
                        painter: SvFieldPainter(
                          hue: _hsv.hue,
                          saturation: _hsv.saturation,
                          value: _hsv.value,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (ctx, box) {
                  final width = box.maxWidth;
                  return SizedBox(
                    height: 28,
                    child: GestureDetector(
                      key: ValueKey('${widget.keyPrefix}-hue'),
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (d) => _setHue(d.localPosition, width),
                      onPanDown: (d) => _setHue(d.localPosition, width),
                      onPanUpdate: (d) => _setHue(d.localPosition, width),
                      child: CustomPaint(
                        size: Size(width, 28),
                        painter: HueBarPainter(hue: _hsv.hue, thumb: selected),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: ValueKey('${widget.keyPrefix}-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.t('Cancel')),
        ),
        FilledButton(
          key: ValueKey('${widget.keyPrefix}-apply'),
          style: FilledButton.styleFrom(
            backgroundColor: selected,
            foregroundColor: Colors.white,
            minimumSize: const Size(92, 42),
          ),
          onPressed: _apply,
          child: Text(L10n.t('Apply')),
        ),
      ],
    );
  }
}

/// Saturation (x) / brightness (y) field of the custom accent palette.
class SvFieldPainter extends CustomPainter {
  SvFieldPainter({required this.hue, required this.saturation, required this.value});

  final double hue;
  final double saturation;
  final double value;

  /// Inset of the gradient field so the thumb stays fully visible at the edges.
  static const double pad = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(pad, pad, size.width - pad * 2, size.height - pad * 2);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));
    final h = hue >= 360 ? 0.0 : hue;
    canvas.drawRect(rect, Paint()..color = HSVColor.fromAHSV(1, h, 1, 1).toColor());
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, Color(0x00FFFFFF)],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Colors.black],
        ).createShader(rect),
    );
    canvas.restore();
    final thumb = Offset(rect.left + saturation * rect.width, rect.top + (1 - value) * rect.height);
    canvas.drawCircle(thumb, 9, Paint()..color = HSVColor.fromAHSV(1, h, saturation, value).toColor());
    canvas.drawCircle(
      thumb,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawCircle(
      thumb,
      10.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(covariant SvFieldPainter old) =>
      old.hue != hue || old.saturation != saturation || old.value != value;
}

/// Rainbow hue bar with a thumb in the currently selected colour.
class HueBarPainter extends CustomPainter {
  HueBarPainter({required this.hue, required this.thumb});

  final double hue;
  final Color thumb;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Rect.fromLTWH(0, size.height / 2 - 7, size.width, 14);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, const Radius.circular(7)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (final h in const [0.0, 60.0, 120.0, 180.0, 240.0, 300.0, 360.0])
              HSVColor.fromAHSV(1, h >= 360 ? 0 : h, 1, 1).toColor(),
          ],
        ).createShader(bar),
    );
    final x = (hue / 360.0).clamp(0.0, 1.0) * size.width;
    final center = Offset(x.clamp(9.0, size.width - 9.0), size.height / 2);
    canvas.drawCircle(center, 9, Paint()..color = thumb);
    canvas.drawCircle(
      center,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
    canvas.drawCircle(
      center,
      10.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(covariant HueBarPainter old) => old.hue != hue || old.thumb != thumb;
}

