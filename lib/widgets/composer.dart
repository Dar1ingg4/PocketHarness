import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Pending approval request (elicitation) scraped from Bionic's composer.
/// Shown right above the input, like in Bionic on the PC.
class PendingApprovalCard extends StatelessWidget {
  const PendingApprovalCard({
    super.key,
    required this.approval,
    required this.busy,
    required this.onChoose,
    this.canAnswer = true,
  });

  final PendingApproval approval;
  final bool busy;
  final bool canAnswer;
  final void Function(String label) onChoose;

  @override
  Widget build(BuildContext context) {
    final title = approval.title.isNotEmpty ? approval.title : 'Approval request';
    final description = approval.description;
    final question = approval.question;
    final choices = approval.choices;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: BColor.amber.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 15, color: BColor.amber),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text),
                ),
              ),
              if (busy)
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
          if (description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                description,
                style: const TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
              ),
            ),
          if (question.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                question,
                style: const TextStyle(fontSize: 13.5, height: 1.45, color: BColor.text),
              ),
            ),
          if (!canAnswer)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Answer on the PC — this device is not allowed to answer.',
                style: TextStyle(fontSize: 12.5, color: BColor.amber),
              ),
            )
          else if (choices.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Open the harness on the PC to answer this request.',
                style: TextStyle(fontSize: 12.5, color: BColor.amber),
              ),
            )
          else ...[
            const SizedBox(height: 10),
            for (var i = 0; i < choices.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == choices.length - 1 ? 0 : 6),
                child: _ChoiceButton(
                  label: choices[i],
                  enabled: !busy,
                  onTap: () => onChoose(choices[i]),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({required this.label, required this.enabled, required this.onTap});

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BColor.panelHi,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? onTap : null,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: BColor.borderHi),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.3,
              color: enabled ? BColor.text : BColor.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom composer: multiline input, model/reasoning chip and Send/Stop/Queue
/// button. Mirrors Bionic's composer adapted to a phone-width layout.
class ComposerBar extends StatelessWidget {
  const ComposerBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hasText,
    required this.working,
    required this.busy,
    required this.enabled,
    required this.modelLabel,
    required this.reasoningLabel,
    required this.hint,
    required this.onChanged,
    required this.onSend,
    required this.onStop,
    required this.onModelTap,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasText;
  final bool working;
  final bool busy;
  final bool enabled;
  final String modelLabel;
  final String reasoningLabel;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final VoidCallback? onModelTap;

  @override
  Widget build(BuildContext context) {
    final showStop = working && !hasText;
    final canSend = enabled && hasText && !busy;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            minLines: 1,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 15, height: 1.4, color: BColor.text),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 15, color: BColor.muted),
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(16, 13, 16, 6),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: onModelTap == null
                        ? const SizedBox.shrink()
                        : _ModelChip(model: modelLabel, reasoning: reasoningLabel, onTap: enabled ? onModelTap : null),
                  ),
                ),
                const SizedBox(width: 8),
                if (showStop)
                  _RoundButton(
                    key: const ValueKey('composer-stop'),
                    tooltip: 'Stop',
                    icon: Icons.stop_rounded,
                    background: BColor.panelHi,
                    foreground: BColor.text,
                    busy: busy,
                    onTap: enabled && !busy ? onStop : null,
                  )
                else
                  _RoundButton(
                    key: const ValueKey('composer-send'),
                    tooltip: working ? 'Add to send queue' : 'Send',
                    icon: working ? Icons.playlist_add_rounded : Icons.arrow_upward_rounded,
                    background: canSend ? BColor.accent : BColor.panelHi,
                    foreground: canSend ? Colors.white : BColor.muted,
                    busy: busy,
                    onTap: canSend ? onSend : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelChip extends StatelessWidget {
  const _ModelChip({required this.model, required this.reasoning, this.onTap});

  final String model;
  final String reasoning;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = model.trim();
    return Material(
      color: BColor.panelHi,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_outlined, size: 15, color: BColor.dim),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  name.isEmpty ? 'Model' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: BColor.text),
                ),
              ),
              if (reasoning.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  reasoning,
                  style: const TextStyle(fontSize: 12.5, color: BColor.muted),
                ),
              ],
              const SizedBox(width: 2),
              const Icon(Icons.expand_more_rounded, size: 16, color: BColor.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.busy,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color background;
  final Color foreground;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: busy
                ? Padding(
                    padding: const EdgeInsets.all(11),
                    child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                  )
                : Icon(icon, size: 19, color: foreground),
          ),
        ),
      ),
    );
  }
}
