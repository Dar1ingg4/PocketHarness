import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n.dart';
import '../../theme.dart';

/// Shared building blocks of the desktop control room. They stay inside the
/// mobile app's palette (BColor) so both apps read as one product, with
/// desktop density: 38 px controls, 14 px card radius, 1 px borders, no glow.
const double kSidebarWidth = 236;
const double kSidebarRailWidth = 64;
const double kPageMaxWidth = 1080;
const EdgeInsets kPagePadding = EdgeInsets.fromLTRB(32, 26, 32, 44);

const TextStyle kMono = TextStyle(
  fontFamily: 'Consolas',
  fontFamilyFallback: ['Cascadia Mono', 'Courier New', 'monospace'],
  fontSize: 12.5,
  height: 1.35,
);

TextStyle monoStyle({double size = 12.5, Color? color, FontWeight? weight}) =>
    kMono.copyWith(fontSize: size, color: color ?? BColor.text, fontWeight: weight);

void showDSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(
        children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, size: 17, color: error ? BColor.red : BColor.green),
          const SizedBox(width: 9),
          Expanded(child: Text(message, style: TextStyle(color: BColor.text, fontSize: 13))),
        ],
      ),
      duration: Duration(milliseconds: error ? 4200 : 2200),
    ));
}

Future<void> copyToClipboard(BuildContext context, String value, {String? message}) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (context.mounted) showDSnack(context, message ?? tr(context, 'Copied'));
}

class DPageHeader extends StatelessWidget {
  const DPageHeader({super.key, required this.title, required this.subtitle, this.trailing});

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: BColor.text)),
                const SizedBox(height: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Text(subtitle, style: TextStyle(fontSize: 13, height: 1.4, color: BColor.dim)),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 16), trailing!],
        ],
      ),
    );
  }
}

class DCard extends StatelessWidget {
  const DCard({
    super.key,
    this.title,
    this.subtitle,
    this.trailing,
    this.leadingIcon,
    this.borderColor,
    this.padding = const EdgeInsets.all(18),
    required this.child,
  });

  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? leadingIcon;
  final Color? borderColor;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasHeader = title != null || trailing != null;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leadingIcon != null) Padding(
                  padding: const EdgeInsets.only(top: 1, right: 9),
                  child: Icon(leadingIcon, size: 18, color: BColor.dim),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(title!, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text)),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim)),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

class DSectionTitle extends StatelessWidget {
  const DSectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: BColor.dim),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class DStatusPill extends StatelessWidget {
  const DStatusPill({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12.5, color: color), const SizedBox(width: 4)],
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, height: 1.25, color: color)),
        ],
      ),
    );
  }
}

class DChip extends StatelessWidget {
  const DChip(this.label, {super.key, this.color, this.mono = false});
  final String label;
  final Color? color;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: BColor.chip,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: BColor.border),
      ),
      child: Text(
        label,
        style: mono
            ? monoStyle(size: 11, color: color ?? BColor.dim)
            : TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, height: 1.3, color: color ?? BColor.dim),
      ),
    );
  }
}

class DCheckRow extends StatelessWidget {
  const DCheckRow({super.key, required this.ok, required this.text, this.index});

  final bool ok;
  final String text;
  final int? index;

  @override
  Widget build(BuildContext context) {
    final color = ok ? BColor.green : BColor.red;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (index != null)
            SizedBox(
              width: 20,
              child: Text('$index.', style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.muted)),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 16, color: color),
          ),
          const SizedBox(width: 7),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.4, color: ok ? BColor.text : color))),
        ],
      ),
    );
  }
}

class DNotice extends StatelessWidget {
  const DNotice({super.key, required this.icon, required this.color, required this.text, this.action, this.busy = false, this.trailing});

  final IconData icon;
  final Color color;
  final String text;
  final Widget? action;
  final Widget? trailing;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: BColor.isLight ? 0.1 : 0.12),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (busy)
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: color))
          else
            Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.4, color: BColor.text))),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

class DEmptyState extends StatelessWidget {
  const DEmptyState({super.key, required this.icon, required this.title, required this.text, this.action});

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 30),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 26, color: BColor.muted),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text)),
          const SizedBox(height: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.45, color: BColor.dim)),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

class DKeyValue extends StatelessWidget {
  const DKeyValue({super.key, required this.label, required this.value, this.mono = false, this.valueColor});

  final String label;
  final String value;
  final bool mono;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 148, child: Text(label, style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim))),
          Expanded(
            child: SelectableText(
              value,
              style: mono
                  ? monoStyle(size: 12.5, color: valueColor ?? BColor.text)
                  : TextStyle(fontSize: 13, height: 1.4, color: valueColor ?? BColor.text),
            ),
          ),
        ],
      ),
    );
  }
}

class DIconButton extends StatelessWidget {
  const DIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.color, this.size = 32, this.iconSize = 17});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: size,
        height: size,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: iconSize,
          splashRadius: size * 0.6,
          icon: Icon(icon, color: onPressed == null ? BColor.muted : (color ?? BColor.dim)),
          onPressed: onPressed,
        ),
      ),
    );
  }
}

/// Monospace value with a copy button: addresses, codes and pairing URIs.
class DAddressBox extends StatelessWidget {
  const DAddressBox({super.key, required this.value, this.copyLabel, this.large = false, this.trailing});

  final String value;
  final String? copyLabel;
  final bool large;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(12, large ? 10 : 7, 6, large ? 10 : 7),
      decoration: BoxDecoration(
        color: BColor.codeBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BColor.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              value,
              style: monoStyle(size: large ? 18 : 13.5, weight: large ? FontWeight.w700 : FontWeight.w500),
            ),
          ),
          ?trailing,
          DIconButton(
            icon: Icons.copy_rounded,
            tooltip: copyLabel ?? tr(context, 'Copy'),
            onPressed: () => copyToClipboard(context, value),
          ),
        ],
      ),
    );
  }
}

/// Vertical rhythm helper for stacked cards.
class DStack extends StatelessWidget {
  const DStack({super.key, required this.children, this.gap = 14});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          children[i],
        ],
      ],
    );
  }
}

/// Small labeled on/off switch row used in settings and scope pickers.
class DSwitchRow extends StatelessWidget {
  const DSwitchRow({super.key, required this.label, this.subtitle, required this.value, required this.onChanged});

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: BColor.text)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: TextStyle(fontSize: 12, height: 1.35, color: BColor.dim)),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.white,
          activeTrackColor: BColor.accent,
          inactiveThumbColor: BColor.dim,
          inactiveTrackColor: BColor.chip,
        ),
      ],
    );
  }
}
