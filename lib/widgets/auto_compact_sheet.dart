import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';
import 'package:flutter/services.dart';

import '../auto_compact.dart';
import '../theme.dart';

/// Bottom sheet for the per-session auto-compact setting, in the same style as
/// [ShellModeSheet]: a switch for the session and the context size (tokens)
/// at which `/compact` is sent automatically. Pops with the new config, or
/// null when dismissed.
class AutoCompactSheet extends StatefulWidget {
  const AutoCompactSheet({super.key, required this.config, this.currentTokens});

  final AutoCompactConfig config;

  /// Current context size of the session, shown as a hint.
  final int? currentTokens;

  @override
  State<AutoCompactSheet> createState() => _AutoCompactSheetState();
}

class _AutoCompactSheetState extends State<AutoCompactSheet> {
  late bool _enabled;
  late final TextEditingController _threshold;
  String? _error;

  @override
  void initState() {
    super.initState();
    _enabled = widget.config.enabled;
    _threshold = TextEditingController(text: '${widget.config.threshold}');
  }

  @override
  void dispose() {
    _threshold.dispose();
    super.dispose();
  }

  void _save() {
    final v = int.tryParse(_threshold.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (v == null || v < AutoCompactConfig.minThreshold || v > AutoCompactConfig.maxThreshold) {
      setState(() => _error = 'Enter ${AutoCompactConfig.minThreshold}–${AutoCompactConfig.maxThreshold} tokens');
      return;
    }
    Navigator.of(context).pop(AutoCompactConfig(enabled: _enabled, threshold: v));
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.currentTokens;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Auto-compact',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
            ),
            const SizedBox(height: 4),
            const Text(
              'Send /compact automatically when the context grows too large',
              style: TextStyle(fontSize: 12.5, color: BColor.dim),
            ),
            const SizedBox(height: 12),
            Material(
              color: _enabled ? BColor.accent.withValues(alpha: 0.12) : BColor.panelHi,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: _enabled ? BColor.accent.withValues(alpha: 0.6) : BColor.borderHi),
              ),
              child: SwitchListTile(
                key: const ValueKey('auto-compact-switch'),
                value: _enabled,
                activeThumbColor: Colors.white,
                activeTrackColor: BColor.accent,
                onChanged: (v) => setState(() {
                  _enabled = v;
                  _error = null;
                }),
                title: const Text(
                  'Auto-compact for this session',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text),
                ),
                subtitle: const Text(
                  'Runs /compact for this chat only, when the agent is idle.',
                  style: TextStyle(fontSize: 12.5, height: 1.3, color: BColor.dim),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Context limit (tokens)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: BColor.text),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const ValueKey('auto-compact-threshold'),
              controller: _threshold,
              enabled: _enabled,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 15, color: BColor.text),
              decoration: InputDecoration(
                hintText: '${AutoCompactConfig.defaultThreshold}',
                hintStyle: const TextStyle(color: BColor.muted),
                suffixText: 'tokens',
                suffixStyle: const TextStyle(fontSize: 12.5, color: BColor.dim),
                errorText: _error,
                errorStyle: const TextStyle(fontSize: 12, color: BColor.red),
                filled: true,
                fillColor: BColor.panelHi,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: BColor.borderHi),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: BColor.borderHi),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: BColor.accent),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: BColor.border),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'When the context reaches this many tokens, PocketHarness sends /compact to this chat.'
              '${now != null ? ' Now: ${formatTokens(now)} tokens.' : ''}',
              style: const TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('auto-compact-cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: BColor.text,
                      side: const BorderSide(color: BColor.borderHi),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('auto-compact-save'),
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: BColor.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
