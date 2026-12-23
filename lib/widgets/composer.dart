import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../auto_compact.dart';
import '../control_text.dart';
import '../models.dart';
import '../quick_phrases.dart';
import '../theme.dart';

/// Values returned by the composer actions menu (the same buttons that used to
/// sit in the composer row: paste image, auto-compact and send later).
const String _kComposerActionPaste = 'paste-image';
const String _kComposerActionAutoCompact = 'auto-compact';
const String _kComposerActionSendLater = 'send-later';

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
              Icon(Icons.hourglass_top_rounded, size: 15, color: BColor.amber),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text),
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
                style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
              ),
            ),
          if (question.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                question,
                style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.text),
              ),
            ),
          if (!canAnswer)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Answer on the PC — this device is not allowed to answer.',
                style: TextStyle(fontSize: 12.5, color: BColor.amber),
              ),
            )
          else if (choices.isEmpty)
            Padding(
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

/// Bottom composer: attachments strip, multiline input, and a row of
/// attach / model / shell-mode / voice / Send(Stop) controls. Mirrors Bionic's
/// composer adapted to a phone-width layout.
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
    this.attachments = const [],
    this.onRemoveAttachment,
    this.uploading = false,
    this.onAttachTap,
    this.onVoiceTap,
    this.voiceBusy = false,
    this.voiceListening = false,
    this.shellMode,
    this.onShellTap,
    this.autoCompact,
    this.onAutoCompactTap,
    this.quickPhrases = const [],
    this.onQuickPhrase,
    this.onSendLaterTap,
    this.scheduling = false,
    this.onPasteImage,
    this.pasteBusy = false,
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

  /// Files already uploaded to the gateway, attached to the next message.
  final List<UploadedFile> attachments;
  final ValueChanged<UploadedFile>? onRemoveAttachment;
  final bool uploading;
  final VoidCallback? onAttachTap;
  final VoidCallback? onVoiceTap;
  final bool voiceBusy;
  final bool voiceListening;

  /// Shell-command approval policy (off | manualReview | autoReview | allowAll).
  /// Null hides the Shell mode button (harness/gateway has no such feature).
  final String? shellMode;
  final VoidCallback? onShellTap;

  /// Auto-compact setting of this session. Null hides the Auto-compact button
  /// (harness without slash commands, or a view-only device).
  final AutoCompactConfig? autoCompact;
  final VoidCallback? onAutoCompactTap;

  /// Editable quick phrases shown right above the input (tap to insert).
  final List<QuickPhrase> quickPhrases;
  final ValueChanged<QuickPhrase>? onQuickPhrase;

  /// Opens the "send later" picker (null hides the clock button).
  final VoidCallback? onSendLaterTap;
  final bool scheduling;

  /// Uploads an image from the phone's clipboard (null hides the item).
  final VoidCallback? onPasteImage;
  final bool pasteBusy;

  bool get _showPaste => onPasteImage != null;
  bool get _showAutoCompact => autoCompact != null;
  bool get _showSendLater => onSendLaterTap != null && (hasText || attachments.isNotEmpty);
  bool get _hasActions => _showPaste || _showAutoCompact || _showSendLater;

  /// Expands the packed actions menu above the composer. The items render the
  /// same widgets (icon, colour, tooltip, busy state) that used to sit in the
  /// row, so only the packaging changes.
  Future<void> _openActionsMenu(BuildContext context) async {
    // Drop focus before expanding so the keyboard does not come back when the
    // menu closes.
    FocusManager.instance.primaryFocus?.unfocus();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: Colors.black54,
      builder: _buildActionsSheet,
    );
    if (choice == null) return;
    switch (choice) {
      case _kComposerActionPaste:
        onPasteImage?.call();
      case _kComposerActionAutoCompact:
        onAutoCompactTap?.call();
      case _kComposerActionSendLater:
        onSendLaterTap?.call();
    }
  }

  Widget _buildActionsSheet(BuildContext sheetCtx) {
    final hasAtt = attachments.isNotEmpty;
    final items = <Widget>[
      // The exact same three buttons as before, just packed into one menu.
      if (_showPaste)
        _ComposerIconButton(
          key: const ValueKey('composer-paste-image'),
          tooltip: tr(sheetCtx, 'Paste image from clipboard'),
          icon: Icons.content_paste_rounded,
          busy: pasteBusy,
          onTap: enabled && !pasteBusy && !uploading
              ? () => Navigator.of(sheetCtx).pop(_kComposerActionPaste)
              : null,
        ),
      if (_showAutoCompact)
        _AutoCompactButton(
          config: autoCompact!,
          onTap: enabled && onAutoCompactTap != null
              ? () => Navigator.of(sheetCtx).pop(_kComposerActionAutoCompact)
              : null,
        ),
      if (onSendLaterTap != null && (hasText || hasAtt))
        _ComposerIconButton(
          key: const ValueKey('composer-send-later'),
          tooltip: tr(sheetCtx, 'Send later'),
          icon: Icons.schedule_send_rounded,
          color: BColor.amber,
          busy: scheduling,
          onTap: enabled && !busy && !scheduling
              ? () => Navigator.of(sheetCtx).pop(_kComposerActionSendLater)
              : null,
        ),
    ];
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Material(
            color: BColor.panel,
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: BColor.border),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: items),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasAtt = attachments.isNotEmpty;
    final showStop = working && !hasText && !hasAtt;
    final canSend = enabled && (hasText || hasAtt) && !busy && !uploading;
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
          if (hasAtt || uploading)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                children: [
                  for (final a in attachments)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _AttachmentChip(file: a, onRemove: onRemoveAttachment == null ? null : () => onRemoveAttachment!(a)),
                    ),
                  if (uploading)
                    const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: _UploadingChip(),
                    ),
                ],
              ),
            ),
          if (quickPhrases.isNotEmpty && onQuickPhrase != null)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                children: [
                  for (final p in quickPhrases)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _QuickPhraseChip(
                        phrase: p,
                        onTap: enabled && !busy ? () => onQuickPhrase!(p) : null,
                      ),
                    ),
                ],
              ),
            ),
          TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: enabled,
            minLines: 1,
            maxLines: 6,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            onChanged: onChanged,
            style: TextStyle(fontSize: 15, height: 1.4, color: BColor.text),
            decoration: InputDecoration(
              hintText: tr(context, hint),
              hintStyle: TextStyle(fontSize: 15, color: BColor.muted),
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
            padding: const EdgeInsets.fromLTRB(6, 2, 8, 8),
            child: Row(
              children: [
                if (onAttachTap != null)
                  _ComposerIconButton(
                    key: const ValueKey('composer-attach'),
                    tooltip: tr(context, 'Attach files'),
                    icon: Icons.attach_file_rounded,
                    busy: uploading,
                    onTap: enabled && !uploading ? onAttachTap : null,
                  ),
                Flexible(
                  flex: 5,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: onModelTap == null && modelLabel.trim().isEmpty
                        ? const SizedBox.shrink()
                        : _ModelChip(model: modelLabel, reasoning: reasoningLabel, onTap: enabled ? onModelTap : null),
                  ),
                ),
                if (_hasActions)
                  _ComposerIconButton(
                    key: const ValueKey('composer-more-actions'),
                    tooltip: tr(context, 'More actions'),
                    icon: Icons.more_horiz_rounded,
                    color: autoCompact?.enabled == true ? BColor.accent : BColor.dim,
                    onTap: enabled ? () => _openActionsMenu(context) : null,
                  ),
                if (shellMode != null)
                  _ShellModeButton(mode: shellMode!, onTap: enabled ? onShellTap : null),
                if (onVoiceTap != null)
                  _ComposerIconButton(
                    key: const ValueKey('composer-voice'),
                    tooltip: tr(context, voiceListening ? 'Stop dictation' : 'Dictate a message'),
                    icon: voiceListening ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
                    color: voiceListening ? BColor.red : BColor.dim,
                    busy: voiceBusy,
                    onTap: enabled ? onVoiceTap : null,
                  ),
                const SizedBox(width: 4),
                if (showStop)
                  _RoundButton(
                    key: const ValueKey('composer-stop'),
                    tooltip: tr(context, 'Stop'),
                    icon: Icons.stop_rounded,
                    background: BColor.panelHi,
                    foreground: BColor.text,
                    busy: busy,
                    onTap: enabled && !busy ? onStop : null,
                  )
                else
                  _RoundButton(
                    key: const ValueKey('composer-send'),
                    tooltip: tr(context, working ? 'Add to send queue' : 'Send'),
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

class _QuickPhraseChip extends StatelessWidget {
  const _QuickPhraseChip({required this.phrase, this.onTap});

  final QuickPhrase phrase;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BColor.panelHi,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('quick-phrase-${phrase.text}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: BColor.borderHi),
          ),
          child: Text(
            phrase.label,
            style: TextStyle(fontSize: 12.5, color: onTap == null ? BColor.muted : BColor.dim),
          ),
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.file, this.onRemove});

  final UploadedFile file;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 0, 2, 0),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BColor.borderHi),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_mimeIcon(file.mime), size: 14, color: BColor.dim),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              file.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: BColor.text),
            ),
          ),
          const SizedBox(width: 5),
          Text(formatFileSize(file.size), style: TextStyle(fontSize: 11, color: BColor.muted)),
          if (onRemove != null)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onRemove,
              child: Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.close_rounded, size: 14, color: BColor.dim),
              ),
            )
          else
            const SizedBox(width: 6),
        ],
      ),
    );
  }
}

IconData _mimeIcon(String mime) {
  if (mime.startsWith('image/')) return Icons.image_outlined;
  if (mime == 'application/pdf') return Icons.picture_as_pdf_outlined;
  if (mime.startsWith('text/') || mime == 'application/json' || mime == 'application/xml') {
    return Icons.description_outlined;
  }
  if (mime.startsWith('audio/')) return Icons.audio_file_outlined;
  if (mime.startsWith('video/')) return Icons.video_file_outlined;
  return Icons.insert_drive_file_outlined;
}

class _UploadingChip extends StatelessWidget {
  const _UploadingChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BColor.borderHi),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 7),
          Text('Uploading…', style: TextStyle(fontSize: 12.5, color: BColor.dim)),
        ],
      ),
    );
  }
}

/// Auto-compact button (left of the Shell mode button): accent when the
/// session compacts itself, dim when off.
class _AutoCompactButton extends StatelessWidget {
  const _AutoCompactButton({required this.config, this.onTap});

  final AutoCompactConfig config;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = config.enabled;
    return _ComposerIconButton(
      key: const ValueKey('composer-auto-compact'),
      tooltip: enabled
          ? tr(context, 'Auto-compact: on at ${formatTokens(config.threshold)} tokens')
          : tr(context, 'Auto-compact: off'),
      icon: Icons.compress_rounded,
      color: enabled ? BColor.accent : BColor.dim,
      onTap: onTap,
    );
  }
}

/// Shell-command approval mode button: icon + colour depend on the policy.
class _ShellModeButton extends StatelessWidget {
  const _ShellModeButton({required this.mode, this.onTap});

  final String mode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final info = shellModeInfo(mode);
    final IconData icon;
    Color color;
    switch (info.id) {
      case 'off':
        icon = Icons.terminal_rounded;
        color = BColor.muted;
      case 'manualReview':
        icon = Icons.shield_outlined;
        color = BColor.dim;
      case 'allowAll':
        icon = Icons.warning_amber_rounded;
        color = BColor.amber;
      default:
        icon = Icons.auto_mode_rounded;
        color = BColor.dim;
    }
    return _ComposerIconButton(
      key: const ValueKey('composer-shell'),
      tooltip: tr(context, 'Shell mode: ${info.label}'),
      icon: icon,
      color: color,
      onTap: onTap,
    );
  }
}

class _ComposerIconButton extends StatelessWidget {
  const _ComposerIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.color,
    this.busy = false,
  });

  final String tooltip;
  final IconData icon;
  final Color? color;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: busy
              ? Padding(
                  padding: const EdgeInsets.all(10),
                  child: CircularProgressIndicator(strokeWidth: 2, color: color ?? BColor.dim),
                )
              : Icon(icon, size: 20, color: onTap == null ? BColor.muted : (color ?? BColor.dim)),
        ),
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
              Icon(Icons.cloud_outlined, size: 15, color: BColor.dim),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  name.isEmpty ? 'Model' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: BColor.text),
                ),
              ),
              if (reasoning.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(
                  reasoning,
                  style: TextStyle(fontSize: 12.5, color: BColor.muted),
                ),
              ],
              const SizedBox(width: 2),
              Icon(Icons.expand_more_rounded, size: 16, color: BColor.muted),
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
