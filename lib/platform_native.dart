import 'package:flutter/services.dart';

/// What the Android side reports about voice dictation (MainActivity.speechDiagnose).
///
/// Android's SpeechRecognizer answers ERROR_INSUFFICIENT_PERMISSIONS
/// ("error_permission") when the recognition service's own check for the
/// caller fails — that is not always "PocketHarness has no microphone":
/// the app-op can be blocked while the permission looks granted, the
/// recognizer app (Google speech services, Xiaomi's speech service, …) can
/// lack its own microphone permission, or PocketHarness itself can be picked
/// as the phone's recognition service.
class SpeechDiagnosis {
  const SpeechDiagnosis({
    required this.recordAudio,
    this.micAppOp = 'unknown',
    this.recognizerComponent,
    this.recognizerPackage,
    this.recognizerLabel,
    this.recognizerExists = false,
    this.recognizerRecordAudio,
    this.ownPackage = '',
  });

  /// PocketHarness holds the RECORD_AUDIO runtime permission.
  final bool recordAudio;

  /// AppOps mode of android:record_audio: allowed / ignored / errored /
  /// foreground / default / unknown.
  final String micAppOp;

  /// The phone's default recognition service component (pkg/class), if set.
  final String? recognizerComponent;
  final String? recognizerPackage;
  final String? recognizerLabel;
  final bool recognizerExists;

  /// Whether the recognizer app holds its own RECORD_AUDIO permission.
  final bool? recognizerRecordAudio;
  final String ownPackage;

  factory SpeechDiagnosis.fromMap(Map<Object?, Object?> m) {
    return SpeechDiagnosis(
      recordAudio: m['recordAudio'] == true,
      micAppOp: (m['micAppOp'] as String?) ?? 'unknown',
      recognizerComponent: m['recognizerComponent'] as String?,
      recognizerPackage: m['recognizerPackage'] as String?,
      recognizerLabel: m['recognizerLabel'] as String?,
      recognizerExists: m['recognizerExists'] == true,
      recognizerRecordAudio: m['recognizerRecordAudio'] as bool?,
      ownPackage: (m['ownPackage'] as String?) ?? '',
    );
  }

  /// The system privacy switch blocks the microphone even though the
  /// permission is granted (MIUI privacy protection, AppOps).
  bool get micBlockedByAppOp => micAppOp == 'ignored' || micAppOp == 'errored';

  /// PocketHarness itself is selected as the default speech recognition service.
  bool get recognizerIsOwnApp =>
      recognizerPackage != null && ownPackage.isNotEmpty && recognizerPackage == ownPackage;

  String get recognizerName {
    final l = recognizerLabel?.trim() ?? '';
    if (l.isNotEmpty) return l;
    return recognizerPackage ?? 'Speech recognition service';
  }
}

enum VoiceFixKind {
  /// Ask for the RECORD_AUDIO runtime permission again.
  requestPermission,

  /// Open the PocketHarness app details page (permissions).
  appSettings,

  /// Open the recognizer app's details page (its own permissions).
  recognizerSettings,

  /// Open the system "Voice input" settings to pick another recognizer.
  voiceInputSettings,
}

class VoiceFix {
  const VoiceFix({required this.label, required this.kind});
  final String label;
  final VoiceFixKind kind;
}

/// Human explanation of why dictation was refused, plus the settings pages
/// that can fix it.
class VoiceProblem {
  const VoiceProblem({required this.title, required this.message, required this.fixes});
  final String title;
  final String message;
  final List<VoiceFix> fixes;
}

/// Maps a [SpeechDiagnosis] to the message shown to the user. Pure function so
/// the wording for every device state can be unit-tested.
VoiceProblem voiceProblemFor(SpeechDiagnosis d) {
  if (!d.recordAudio) {
    return const VoiceProblem(
      title: 'Microphone permission is off',
      message: 'PocketHarness is not allowed to use the microphone right now. '
          'Allow Microphone for PocketHarness and tap the mic button again.',
      fixes: [
        VoiceFix(label: 'Allow microphone', kind: VoiceFixKind.requestPermission),
        VoiceFix(label: 'App settings', kind: VoiceFixKind.appSettings),
      ],
    );
  }
  if (d.micBlockedByAppOp) {
    return const VoiceProblem(
      title: 'Microphone is blocked by the system',
      message: 'The permission is granted, but the system privacy switch (AppOps) still blocks the microphone for PocketHarness. '
          'Open the app settings and allow Microphone there; on Xiaomi/MIUI also check Privacy protection → Microphone access.',
      fixes: [
        VoiceFix(label: 'App settings', kind: VoiceFixKind.appSettings),
        VoiceFix(label: 'Voice input settings', kind: VoiceFixKind.voiceInputSettings),
      ],
    );
  }
  if (d.recognizerIsOwnApp) {
    return const VoiceProblem(
      title: 'Speech recognition is set up wrongly',
      message: 'PocketHarness is selected as the phone\'s speech recognition service, but it is not one. '
          'Choose another recognizer — for example Google speech services — in Voice input settings.',
      fixes: [
        VoiceFix(label: 'Voice input settings', kind: VoiceFixKind.voiceInputSettings),
      ],
    );
  }
  if (d.recognizerRecordAudio == false) {
    return VoiceProblem(
      title: 'Speech service has no microphone permission',
      message: 'PocketHarness has the microphone, but the phone\'s recognition service “${d.recognizerName}”'
          '${d.recognizerPackage != null ? ' (${d.recognizerPackage})' : ''} is denied its own Microphone permission, '
          'so it refuses every request. Allow Microphone for it, or switch to another recognizer '
          '(for example Google speech services) in Voice input settings.',
      fixes: [
        VoiceFix(label: 'Allow microphone for ${d.recognizerName}', kind: VoiceFixKind.recognizerSettings),
        VoiceFix(label: 'Voice input settings', kind: VoiceFixKind.voiceInputSettings),
      ],
    );
  }
  if (d.recognizerPackage == null || !d.recognizerExists) {
    return const VoiceProblem(
      title: 'No speech recognition service',
      message: 'The phone has no speech recognition service selected. Install or enable Google speech services, '
          'then pick it in Voice input settings.',
      fixes: [
        VoiceFix(label: 'Voice input settings', kind: VoiceFixKind.voiceInputSettings),
      ],
    );
  }
  return VoiceProblem(
    title: 'Voice input was refused',
    message: 'The recognition service “${d.recognizerName}” refused the microphone (error_permission). '
        'Grant Microphone access to it, or switch to another recognizer — for example Google speech services — '
        'in Voice input settings.',
    fixes: [
      VoiceFix(label: 'Voice input settings', kind: VoiceFixKind.voiceInputSettings),
      VoiceFix(label: '${d.recognizerName} settings', kind: VoiceFixKind.recognizerSettings),
    ],
  );
}

/// Bridge to the Android platform channel ("dev.pocketharness.app/platform").
/// Every call degrades gracefully (null / false) on other platforms or when
/// the channel is missing.
class NativePlatform {
  static const MethodChannel _ch = MethodChannel('dev.pocketharness.app/platform');

  static Future<SpeechDiagnosis?> speechDiagnose() async {
    try {
      final m = await _ch.invokeMethod<Map<Object?, Object?>>('speechDiagnose');
      return m == null ? null : SpeechDiagnosis.fromMap(m);
    } catch (_) {
      return null;
    }
  }

  /// Requests RECORD_AUDIO through the system dialog; true when granted.
  static Future<bool> requestRecordAudio() async {
    try {
      return await _ch.invokeMethod<bool>('requestRecordAudio') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the app details page of [package] (default: PocketHarness itself).
  static Future<bool> openAppSettings({String? package}) async {
    try {
      return await _ch.invokeMethod<bool>('openAppSettings', {'package': package}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openVoiceInputSettings() async {
    try {
      return await _ch.invokeMethod<bool>('openVoiceInputSettings') ?? false;
    } catch (_) {
      return false;
    }
  }
}
