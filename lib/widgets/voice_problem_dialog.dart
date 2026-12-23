import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../platform_native.dart';
import '../theme.dart';

/// Shows why voice dictation was refused (see [voiceProblemFor]) with the
/// settings pages that can fix it. Returns true when the microphone was
/// granted right from the dialog and dictation can be retried.
Future<bool> showVoiceProblemDialog(BuildContext context, SpeechDiagnosis diag) async {
  final problem = voiceProblemFor(diag);
  final retry = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      Future<void> runFix(VoiceFix f) async {
        switch (f.kind) {
          case VoiceFixKind.requestPermission:
            final ok = await NativePlatform.requestRecordAudio();
            if (!ctx.mounted) return;
            if (ok) {
              Navigator.of(ctx).pop(true);
            } else {
              ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
                const SnackBar(content: Text('Microphone is still not allowed. Enable it in the app settings.')),
              );
            }
            break;
          case VoiceFixKind.appSettings:
            await NativePlatform.openAppSettings();
            if (ctx.mounted) Navigator.of(ctx).pop(false);
            break;
          case VoiceFixKind.recognizerSettings:
            await NativePlatform.openAppSettings(package: diag.recognizerPackage);
            if (ctx.mounted) Navigator.of(ctx).pop(false);
            break;
          case VoiceFixKind.voiceInputSettings:
            await NativePlatform.openVoiceInputSettings();
            if (ctx.mounted) Navigator.of(ctx).pop(false);
            break;
        }
      }

      return AlertDialog(
        backgroundColor: BColor.panel,
        key: const Key('voice-problem-dialog'),
        title: Row(
          children: [
            const Icon(Icons.mic_off_rounded, size: 20, color: BColor.amber),
            const SizedBox(width: 8),
            Expanded(
              child: Text(problem.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(problem.message, style: const TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim)),
              const SizedBox(height: 14),
              for (final f in problem.fixes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    key: Key('voice-fix-${f.kind.name}'),
                    onPressed: () => runFix(f),
                    icon: Icon(
                      switch (f.kind) {
                        VoiceFixKind.requestPermission => Icons.mic_rounded,
                        VoiceFixKind.appSettings => Icons.settings_rounded,
                        VoiceFixKind.recognizerSettings => Icons.apps_rounded,
                        VoiceFixKind.voiceInputSettings => Icons.record_voice_over_rounded,
                      },
                      size: 18,
                    ),
                    label: Text(f.label, textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Close')),
        ],
      );
    },
  );
  return retry ?? false;
}
