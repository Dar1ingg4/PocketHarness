// Windows-facing helpers of the desktop control room: finding the repo and
// harness executables, probing CDP, opening harnesses in debug mode, autostart
// and stopping processes. Pure path/argument helpers are kept separate so the
// widget tests can exercise them without touching the real system.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'harness_catalog.dart';

String joinPath(String a, String b) {
  if (a.isEmpty) return b;
  final sep = Platform.pathSeparator;
  final left = a.endsWith('/') || a.endsWith('\\') ? a.substring(0, a.length - 1) : a;
  final right = b.startsWith('/') || b.startsWith('\\') ? b.substring(1) : b;
  return '$left$sep$right';
}

bool _hasBridge(String dir) {
  try {
    return File(joinPath(joinPath(dir, 'bridge'), 'bridge.mjs')).existsSync();
  } catch (_) {
    return false;
  }
}

/// Finds the PocketHarness folder (the one that contains bridge/bridge.mjs).
/// Checks the saved folder first, then walks up from the executable and from
/// the current directory (covers `flutter run` and build\windows\x64\runner).
String? findRepoDir({String? configured, String? executablePath, String? currentDir}) {
  bool ok(String? d) => d != null && d.isNotEmpty && _hasBridge(d);
  if (ok(configured)) return configured;
  final starts = <String>[];
  try {
    final exe = executablePath ?? Platform.resolvedExecutable;
    if (exe.isNotEmpty) starts.add(File(exe).parent.path);
  } catch (_) {}
  try {
    starts.add(currentDir ?? Directory.current.path);
  } catch (_) {}
  for (final start in starts) {
    var dir = start;
    for (var i = 0; i < 7; i++) {
      if (ok(dir)) return dir;
      final parent = Directory(dir).parent.path;
      if (parent == dir || parent.isEmpty) break;
      dir = parent;
    }
  }
  return null;
}

/// Candidate Bionic.exe locations: explicit folder first, then the default
/// install folders used by LM Studio Bionic on Windows.
List<String> bionicExeCandidates({Map<String, String>? env}) {
  final e = env ?? Platform.environment;
  final out = <String>[];
  final def = e['BIONIC_EXE_DEFAULT'];
  if (def != null && def.isNotEmpty) out.add(def);
  if (Platform.isWindows) {
    out.add(r'D:\LM Studio Bionic\Bionic.exe');
    final local = e['LOCALAPPDATA'];
    if (local != null) {
      out.add(joinPath(joinPath(joinPath(local, 'Programs'), 'LM Studio Bionic'), 'Bionic.exe'));
      out.add(joinPath(joinPath(local, 'LM Studio Bionic'), 'Bionic.exe'));
      out.add(joinPath(joinPath(joinPath(local, 'Programs'), 'Bionic'), 'Bionic.exe'));
    }
    final pf = e['ProgramFiles'];
    if (pf != null) out.add(joinPath(joinPath(pf, 'LM Studio Bionic'), 'Bionic.exe'));
  }
  return out;
}

String? findBionicExe({Map<String, String>? env}) {
  for (final c in bionicExeCandidates(env: env)) {
    try {
      if (File(c).existsSync()) return c;
    } catch (_) {}
  }
  return null;
}

class HarnessAvailability {
  const HarnessAvailability({required this.available, this.path, this.detail = ''});
  final bool available;
  final String? path;
  final String detail;
}

class CdpStatus {
  const CdpStatus({required this.online, this.browser = ''});
  final bool online;
  final String browser;
}

class BionicLaunchResult {
  const BionicLaunchResult({required this.ok, required this.state, this.message = '', this.browser = '', this.holderName = '', this.holderPid = 0});

  final bool ok;

  /// ready | needs_restart | port_busy | exe_not_found | timeout | error | script_missing
  final String state;
  final String message;
  final String browser;
  final String holderName;
  final int holderPid;

  factory BionicLaunchResult.fromJson(Map<String, dynamic> m) {
    return BionicLaunchResult(
      ok: m['ok'] == true && m['state'] == 'ready',
      state: '${m['state'] ?? 'error'}',
      message: '${m['message'] ?? ''}',
      browser: '${m['browser'] ?? ''}',
      holderName: '${m['holderName'] ?? ''}',
      holderPid: m['holderPid'] is int ? m['holderPid'] as int : int.tryParse('${m['holderPid'] ?? ''}') ?? 0,
    );
  }
}

class DesktopPlatform {
  DesktopPlatform._();

  static final HttpClient _probeClient = HttpClient()..connectionTimeout = const Duration(milliseconds: 1500);

  static Future<Map<String, dynamic>?> _getJson(String url, {Duration timeout = const Duration(milliseconds: 1500)}) async {
    try {
      final req = await _probeClient.getUrl(Uri.parse(url)).timeout(timeout);
      final res = await req.close().timeout(timeout);
      final body = await res.transform(utf8.decoder).join().timeout(timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final decoded = jsonDecode(body);
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<CdpStatus> probeCdp(int port) async {
    final m = await _getJson('http://127.0.0.1:$port/json/version');
    if (m == null) return const CdpStatus(online: false);
    return CdpStatus(online: true, browser: '${m['Browser'] ?? 'CDP'}');
  }

  static Future<bool> isGatewayHealthy(int port) async {
    final m = await _getJson('http://127.0.0.1:$port/api/health', timeout: const Duration(seconds: 2));
    return m != null && m['ok'] == true;
  }

  static Future<HarnessAvailability> probeHarness(DesktopHarness h) async {
    switch (h.kind) {
      case HarnessKind.bionic:
        final exe = findBionicExe();
        return HarnessAvailability(available: exe != null, path: exe);
      case HarnessKind.openai:
        final m = await _getJson('http://127.0.0.1:1234/v1/models', timeout: const Duration(milliseconds: 1200));
        return HarnessAvailability(available: m != null, path: 'http://127.0.0.1:1234/v1');
      case HarnessKind.genericCli:
        return const HarnessAvailability(available: false);
      case HarnessKind.cli:
        final r = await runCapture(Platform.isWindows ? 'where.exe' : 'which', [h.bin]);
        final first = r.out.split(RegExp(r'\r?\n')).map((l) => l.trim()).firstWhere((l) => l.isNotEmpty, orElse: () => '');
        return HarnessAvailability(available: r.code == 0 && first.isNotEmpty, path: first.isEmpty ? null : first);
    }
  }

  /// Runs a command and captures its output (never throws).
  static Future<({int code, String out, String err})> runCapture(String exe, List<String> args, {String? workingDirectory}) async {
    try {
      final r = await Process.run(exe, args, workingDirectory: workingDirectory, stdoutEncoding: utf8, stderrEncoding: utf8).timeout(const Duration(seconds: 20));
      return (code: r.exitCode, out: '${r.stdout ?? ''}', err: '${r.stderr ?? ''}');
    } catch (e) {
      return (code: -1, out: '', err: '$e');
    }
  }

  /// Asks scripts/bionic-debug.ps1 to start Bionic with CDP (or explains why
  /// it cannot). [restart] closes a running Bionic first; the UI asks the user
  /// before passing it.
  static Future<BionicLaunchResult> launchBionicDebug({
    required String repoDir,
    int port = 9222,
    bool restart = false,
  }) async {
    final script = joinPath(joinPath(repoDir, 'scripts'), 'bionic-debug.ps1');
    if (!File(script).existsSync()) {
      return const BionicLaunchResult(ok: false, state: 'script_missing');
    }
    final args = <String>[
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      script,
      '-Port',
      '$port',
      if (restart) '-Restart',
      '-Json',
      '-TimeoutSec',
      '35',
    ];
    final r = await runCapture('powershell.exe', args, workingDirectory: repoDir);
    final lines = r.out.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    for (final line in lines.reversed) {
      if (!line.startsWith('{')) continue;
      try {
        final m = (jsonDecode(line) as Map).cast<String, dynamic>();
        return BionicLaunchResult.fromJson(m);
      } catch (_) {}
    }
    return BionicLaunchResult(ok: false, state: 'error', message: r.err.trim().isNotEmpty ? r.err.trim() : r.out.trim());
  }

  static String? findLmsExe({Map<String, String>? env}) {
    final e = env ?? Platform.environment;
    final home = e['USERPROFILE'] ?? e['HOME'];
    if (home != null) {
      final p = joinPath(joinPath(joinPath(home, '.lmstudio'), 'bin'), 'lms.exe');
      if (File(p).existsSync()) return p;
    }
    return null;
  }

  /// Writes a .cmd launcher for a CLI harness (so the debug terminal stays open
  /// after the process exits) and opens it in a new console window.
  static Future<({bool ok, String error})> launchCliDebug(DesktopHarness h, {required String workDir}) async {
    if (h.debugCommand.isEmpty) return (ok: false, error: 'no_command');
    var command = h.debugCommand;
    if (h.kind == HarnessKind.openai) {
      final lms = findLmsExe();
      if (lms != null) {
        command = '"$lms" server start';
      } else {
        final probe = await runCapture('where.exe', ['lms.exe']);
        if (probe.code != 0) return (ok: false, error: 'lms_not_found');
      }
    }
    try {
      final dir = Directory(joinPath(Directory.systemTemp.path, 'pocketharness'));
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final file = File(joinPath(dir.path, 'debug-${h.id}.cmd'));
      final buf = StringBuffer()
        ..writeln('@echo off')
        ..writeln('title PocketHarness - ${h.name} (debug)')
        ..writeln('cd /d "$workDir"')
        ..writeln('echo Command: $command')
        ..writeln('echo.');
      h.debugEnv.forEach((k, v) => buf.writeln('set "$k=$v"'));
      buf
        ..writeln('call $command')
        ..writeln('echo.')
        ..writeln('echo ${h.name} exited with code %ERRORLEVEL%.')
        ..writeln('pause');
      file.writeAsStringSync(buf.toString(), flush: true);
      if (Platform.isWindows) {
        final ps = "Start-Process -FilePath '${file.path.replaceAll("'", "''")}'";
        await Process.start('powershell.exe', ['-NoProfile', '-Command', ps], mode: ProcessStartMode.detached);
      } else {
        try {
          await Process.start('xdg-open', [file.path], mode: ProcessStartMode.detached);
        } catch (_) {
          await Process.start('open', [file.path], mode: ProcessStartMode.detached);
        }
      }
      return (ok: true, error: '');
    } catch (e) {
      return (ok: false, error: '$e');
    }
  }

  static Future<void> openExternal(String url) async {
    try {
      if (Platform.isWindows) {
        await Process.start('rundll32.exe', ['url.dll,FileProtocolHandler', url], mode: ProcessStartMode.detached);
      } else if (Platform.isMacOS) {
        await Process.start('open', [url], mode: ProcessStartMode.detached);
      } else {
        await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
      }
    } catch (_) {}
  }

  static Future<void> killTree(int pid) async {
    try {
      if (Platform.isWindows) {
        await Process.run('taskkill.exe', ['/PID', '$pid', '/T', '/F']);
      } else {
        Process.killPid(pid, ProcessSignal.sigterm);
      }
    } catch (_) {}
  }

  /// PID of the process listening on [port] on this PC, or null.
  static Future<int?> findPortListenerPid(int port) async {
    if (!Platform.isWindows) {
      final r = await runCapture('sh', ['-c', "lsof -ti tcp:$port -sTCP:LISTEN | head -n 1"]);
      return int.tryParse(r.out.trim());
    }
    final r = await runCapture('powershell.exe', [
      '-NoProfile',
      '-Command',
      "(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue | Select-Object -First 1).OwningProcess",
    ]);
    return int.tryParse(r.out.trim());
  }

  static Future<bool> isBionicRunning() async {
    if (Platform.isWindows) {
      final r = await runCapture('powershell.exe', ['-NoProfile', '-Command', "if (Get-Process -Name Bionic -ErrorAction SilentlyContinue) { 'yes' } else { 'no' }"]);
      return r.out.trim() == 'yes';
    }
    final r = await runCapture('sh', ['-c', 'pgrep -x Bionic || pgrep -x bionic']);
    return r.code == 0;
  }

  static const String _runKey = r'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run';
  static const String _runName = 'PocketHarness';

  static Future<bool> isAutostartEnabled() async {
    if (!Platform.isWindows) return false;
    final r = await runCapture('powershell.exe', [
      '-NoProfile',
      '-Command',
      "(Get-ItemProperty -Path '$_runKey' -Name '$_runName' -ErrorAction SilentlyContinue).'$_runName'",
    ]);
    return r.out.trim().isNotEmpty;
  }

  static Future<({bool ok, String error})> setAutostart(bool enabled, {String? exePath}) async {
    if (!Platform.isWindows) return (ok: false, error: 'unsupported');
    final exe = exePath ?? Platform.resolvedExecutable;
    final ps = enabled
        ? "if (-not (Test-Path '$_runKey')) { New-Item -Path '$_runKey' -Force | Out-Null }; Set-ItemProperty -Path '$_runKey' -Name '$_runName' -Value '\"${exe.replaceAll("'", "''")}\"'"
        : "Remove-ItemProperty -Path '$_runKey' -Name '$_runName' -ErrorAction SilentlyContinue";
    final r = await runCapture('powershell.exe', ['-NoProfile', '-Command', ps]);
    return (ok: r.code == 0, error: r.err.trim());
  }
}
