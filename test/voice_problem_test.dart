import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/platform_native.dart';
import 'package:pocket_harness/widgets/voice_problem_dialog.dart';

void main() {
  test('voiceProblemFor: our own microphone permission is off', () {
    final p = voiceProblemFor(const SpeechDiagnosis(recordAudio: false));
    expect(p.title, 'Microphone permission is off');
    expect(p.fixes.map((f) => f.kind), [VoiceFixKind.requestPermission, VoiceFixKind.appSettings]);
  });

  test('voiceProblemFor: permission granted but the AppOps privacy switch blocks the mic', () {
    final p = voiceProblemFor(const SpeechDiagnosis(recordAudio: true, micAppOp: 'ignored'));
    expect(p.title, 'Microphone is blocked by the system');
    expect(p.message, contains('AppOps'));
    expect(p.fixes.first.kind, VoiceFixKind.appSettings);
  });

  test('voiceProblemFor: the recognizer app itself has no microphone permission', () {
    final p = voiceProblemFor(const SpeechDiagnosis(
      recordAudio: true,
      micAppOp: 'allowed',
      recognizerPackage: 'com.xiaomi.mibrain.speech',
      recognizerLabel: 'Xiaomi Speech',
      recognizerExists: true,
      recognizerRecordAudio: false,
      ownPackage: 'dev.pocketharness.app',
    ));
    expect(p.title, 'Speech service has no microphone permission');
    expect(p.message, contains('Xiaomi Speech'));
    expect(p.message, contains('com.xiaomi.mibrain.speech'));
    expect(p.fixes.first.kind, VoiceFixKind.recognizerSettings);
    expect(p.fixes.first.label, 'Allow microphone for Xiaomi Speech');
    expect(p.fixes.map((f) => f.kind), contains(VoiceFixKind.voiceInputSettings));
  });

  test('voiceProblemFor: PocketHarness itself is the default recognition service', () {
    final p = voiceProblemFor(const SpeechDiagnosis(
      recordAudio: true,
      micAppOp: 'allowed',
      recognizerPackage: 'dev.pocketharness.app',
      recognizerExists: true,
      recognizerRecordAudio: true,
      ownPackage: 'dev.pocketharness.app',
    ));
    expect(p.title, 'Speech recognition is set up wrongly');
    expect(p.fixes.single.kind, VoiceFixKind.voiceInputSettings);
  });

  test('voiceProblemFor: no recognizer installed', () {
    final p = voiceProblemFor(const SpeechDiagnosis(recordAudio: true, micAppOp: 'allowed'));
    expect(p.title, 'No speech recognition service');
    expect(p.fixes.single.kind, VoiceFixKind.voiceInputSettings);
  });

  test('voiceProblemFor: everything looks fine, the recognizer still refused', () {
    final p = voiceProblemFor(const SpeechDiagnosis(
      recordAudio: true,
      micAppOp: 'allowed',
      recognizerPackage: 'com.google.android.tts',
      recognizerLabel: 'Speech Recognition & Synthesis',
      recognizerExists: true,
      recognizerRecordAudio: true,
      ownPackage: 'dev.pocketharness.app',
    ));
    expect(p.title, 'Voice input was refused');
    expect(p.message, contains('error_permission'));
    expect(p.fixes.map((f) => f.kind), [VoiceFixKind.voiceInputSettings, VoiceFixKind.recognizerSettings]);
    expect(p.fixes.last.label, 'Speech Recognition & Synthesis settings');
  });

  testWidgets('voice problem dialog shows the diagnosis and the fix buttons', (tester) async {
    const diag = SpeechDiagnosis(
      recordAudio: true,
      micAppOp: 'allowed',
      recognizerPackage: 'com.xiaomi.mibrain.speech',
      recognizerLabel: 'Xiaomi Speech',
      recognizerExists: true,
      recognizerRecordAudio: false,
      ownPackage: 'dev.pocketharness.app',
    );
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showVoiceProblemDialog(ctx, diag),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('voice-problem-dialog')), findsOneWidget);
    expect(find.text('Speech service has no microphone permission'), findsOneWidget);
    expect(find.byKey(const Key('voice-fix-recognizerSettings')), findsOneWidget);
    expect(find.byKey(const Key('voice-fix-voiceInputSettings')), findsOneWidget);
    expect(find.text('Allow microphone for Xiaomi Speech'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });
}
