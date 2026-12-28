import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop_api.dart';
import 'desktop_models.dart';
import 'desktop_platform.dart';
import 'desktop_settings.dart';
import 'harness_catalog.dart';

enum GatewayPhase { stopped, starting, running, stopping }

/// Owns the PC-side gateway: starts/stops `node bridge/bridge.mjs`, keeps the
/// admin data fresh, and exposes actions that pages call.
class GatewayController extends ChangeNotifier {
  GatewayController(this.prefs);

  final SharedPreferences prefs;

  GatewayPhase phase = GatewayPhase.stopped;

  /// True when the gateway was already running before this app started it
  /// (for example the tray autostart); Stop still works through the port.
  bool external = false;
  int? pid;
  DateTime? startedAt;

  /// Bumped every time the gateway starts; pages key their state on it so a
  /// restart gives them a fresh load (pairing code, devices, ...).
  int runEpoch = 0;

  String repoDir = '';
  int port = 8787;
  String harness = 'bionic';
  String extraArgs = '';
  int cdpPort = 9222;

  DesktopApi? _api;
  DesktopApi? get api => _api;

  Overview? overview;
  NetStatus? net;
  GatewayHealth? health;
  HostStatus? host;
  List<AuditEvent> audit = const [];

  final List<String> logs = [];
  static const int _maxLogLines = 500;

  /// Set by the Logs page so polling refreshes audit events too.
  bool watchAudit = false;

  String? lastError;
  bool firewallBusy = false;

  Process? _process;
  StreamSubscription<String>? _outSub;
  StreamSubscription<String>? _errSub;
  Timer? _pollTimer;
  bool _polling = false;
  bool _disposed = false;
  int _tick = 0;
  int _unreachable = 0;
  bool _stopping = false;

  bool get running => phase == GatewayPhase.running;
  int get pendingCount => overview?.activePending.length ?? 0;
  String get baseUrl => 'http://127.0.0.1:$port';

  Future<Object?> _swallow(Future<Object?> f) => f.then<Object?>((v) => v, onError: (Object e) => e);

  // ---- lifecycle -----------------------------------------------------------

  Future<void> init() async {
    repoDir = findRepoDir(configured: DesktopSettings.repoDir(prefs)) ?? '';
    port = DesktopSettings.port(prefs);
    harness = DesktopSettings.harness(prefs);
    extraArgs = DesktopSettings.extraArgs(prefs);
    cdpPort = DesktopSettings.cdpPort(prefs);
    await _adoptExisting();
  }

  Future<void> _adoptExisting() async {
    if (await DesktopPlatform.isGatewayHealthy(port)) {
      _api = DesktopApi(port: port);
      external = true;
      phase = GatewayPhase.running;
      startedAt = DateTime.now();
      runEpoch++;
      _startPolling();
      unawaited(refreshNow());
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    if (phase != GatewayPhase.stopped) return;
    lastError = null;
    final repo = findRepoDir(configured: repoDir.isNotEmpty ? repoDir : DesktopSettings.repoDir(prefs));
    if (repo == null) {
      lastError = 'repo_not_found';
      _notify();
      return;
    }
    repoDir = repo;
    if (await DesktopPlatform.isGatewayHealthy(port)) {
      await _adoptExisting();
      return;
    }
    phase = GatewayPhase.starting;
    _stopping = false;
    _notify();
    final args = buildGatewayArgs(port: port, harness: harness, extraArgs: extraArgs, cdpPort: cdpPort);
    _addLog('> node ${args.join(' ')}');
    try {
      final proc = await Process.start(
        'node',
        args,
        workingDirectory: joinPath(repo, 'bridge'),
        runInShell: Platform.isWindows,
      );
      _process = proc;
      pid = proc.pid;
      _outSub = proc.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(_addLog);
      _errSub = proc.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen((l) => _addLog(l, err: true));
      unawaited(proc.exitCode.then((code) => _onExit(proc, code)));
      _api = DesktopApi(port: port);
      phase = GatewayPhase.running;
      external = false;
      startedAt = DateTime.now();
      runEpoch++;
      _unreachable = 0;
      _startPolling();
      _notify();
      // Give the bridge a moment to bind, then pull the first snapshot.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (phase == GatewayPhase.running) await refreshNow();
    } catch (e) {
      _process = null;
      pid = null;
      phase = GatewayPhase.stopped;
      lastError = 'node_not_found';
      _addLog('[desktop] could not start the gateway: $e');
      _notify();
    }
  }

  void _onExit(Process proc, int code) {
    if (!identical(_process, proc)) return;
    _addLog('[gateway exited with code $code]');
    _process = null;
    pid = null;
    _stopPolling();
    _api?.close();
    _api = null;
    overview = null;
    net = null;
    health = null;
    host = null;
    audit = const [];
    phase = GatewayPhase.stopped;
    if (!_stopping && code != 0) lastError = _lastLogError() ?? 'Gateway exited with code $code';
    external = false;
    _notify();
  }

  String? _lastLogError() {
    for (final line in logs.reversed) {
      final t = line.trim();
      if (t.isEmpty) continue;
      if (t.startsWith('> ')) continue;
      return t;
    }
    return null;
  }

  Future<void> stop() async {
    if (phase == GatewayPhase.stopped) return;
    final proc = _process;
    final wasExternal = external && proc == null;
    phase = GatewayPhase.stopping;
    _stopping = true;
    _notify();
    _stopPolling();
    if (proc != null) {
      await DesktopPlatform.killTree(proc.pid);
      await proc.exitCode.timeout(const Duration(seconds: 4), onTimeout: () => -1);
    } else if (wasExternal) {
      final owner = await DesktopPlatform.findPortListenerPid(port);
      if (owner != null && owner > 0) {
        await DesktopPlatform.killTree(owner);
        for (var i = 0; i < 12; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 250));
          if (!await DesktopPlatform.isGatewayHealthy(port)) break;
        }
      } else {
        lastError = 'port_owner_unknown';
      }
    }
    _process = null;
    pid = null;
    external = false;
    await _outSub?.cancel();
    await _errSub?.cancel();
    _outSub = null;
    _errSub = null;
    _api?.close();
    _api = null;
    overview = null;
    net = null;
    health = null;
    host = null;
    audit = const [];
    phase = GatewayPhase.stopped;
    _stopping = false;
    _notify();
  }

  Future<void> restart() async {
    await stop();
    await start();
  }

  /// Saves gateway settings from the Settings page. Restarts the gateway when
  /// it is running and something that affects the launch changed.
  Future<void> applySettings({
    required String newRepoDir,
    required int newPort,
    required String newHarness,
    required String newExtraArgs,
    required int newCdpPort,
  }) async {
    final launchChanged = newPort != port || newHarness != harness || newExtraArgs != extraArgs || newCdpPort != cdpPort || newRepoDir != repoDir;
    repoDir = newRepoDir;
    port = newPort;
    harness = newHarness;
    extraArgs = newExtraArgs;
    cdpPort = newCdpPort;
    await DesktopSettings.save(prefs, repoDir: repoDir, port: port, harness: harness, extraArgs: extraArgs, cdpPort: cdpPort);
    if (launchChanged && phase != GatewayPhase.stopped) {
      await restart();
    } else {
      _notify();
    }
  }

  // ---- polling -------------------------------------------------------------

  void _startPolling() {
    _pollTimer?.cancel();
    _tick = 0;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 2000), (_) => unawaited(_poll()));
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _poll() async {
    if (_polling || _disposed) return;
    final api = _api;
    if (api == null) return;
    _polling = true;
    try {
      final results = await Future.wait<Object?>([
        _swallow(api.overview()),
        _swallow(api.health()),
        _swallow(api.hostStatus()),
      ]);
      if (_disposed || !running) return;
      final ov = results[0];
      final he = results[1];
      final ho = results[2];
      if (ov is Overview) {
        _unreachable = 0;
        overview = ov;
        lastError = null;
      } else if (he is GatewayHealth) {
        _unreachable = 0;
      } else {
        _unreachable++;
        if (_unreachable >= 3 && _process == null) {
          // An adopted gateway went away on its own.
          _stopPolling();
          phase = GatewayPhase.stopped;
          external = false;
          _api?.close();
          _api = null;
          overview = null;
          net = null;
          health = null;
          host = null;
          _notify();
          return;
        }
      }
      if (he is GatewayHealth) health = he;
      if (ho is HostStatus) host = ho;
      _tick++;
      if (_tick % 2 == 0) {
        try {
          net = await api.net();
        } catch (_) {}
      }
      if (watchAudit && _tick % 2 == 1) {
        try {
          audit = await api.audit(limit: 80);
        } catch (_) {}
      }
      _notify();
    } finally {
      _polling = false;
    }
  }

  Future<void> refreshNow() async {
    final api = _api;
    if (api == null) return;
    try {
      final results = await Future.wait<Object?>([
        _swallow(api.overview()),
        _swallow(api.health()),
        _swallow(api.net()),
        _swallow(api.hostStatus()),
        if (watchAudit) _swallow(api.audit(limit: 80)),
      ]);
      if (results[0] is Overview) {
        overview = results[0] as Overview;
        _unreachable = 0;
      }
      if (results[1] is GatewayHealth) health = results[1] as GatewayHealth;
      if (results[2] is NetStatus) net = results[2] as NetStatus;
      if (results[3] is HostStatus) host = results[3] as HostStatus;
      if (results.length > 4 && results[4] is List<AuditEvent>) audit = results[4] as List<AuditEvent>;
      _notify();
    } catch (_) {}
  }

  Future<void> refreshAudit() async {
    final api = _api;
    if (api == null) return;
    try {
      audit = await api.audit(limit: 80);
      _notify();
    } catch (_) {}
  }

  /// Waits a little and refreshes the net status (listeners move asynchronously).
  void refreshNetSoon() {
    for (final ms in const [500, 1800, 4000]) {
      Timer(Duration(milliseconds: ms), () {
        final api = _api;
        if (api == null || !running) return;
        api.net().then((v) {
          if (_disposed || !running) return;
          net = v;
          _notify();
        }).catchError((_) {});
      });
    }
  }

  // ---- admin actions ---------------------------------------------------------

  Future<NetStatus?> setNet(String variant, bool enabled) async {
    final api = _api;
    if (api == null) return null;
    try {
      final res = await api.setNet(variant, enabled);
      net = res;
      lastError = null;
      _notify();
      refreshNetSoon();
      return res;
    } on DesktopApiException catch (e) {
      lastError = e.message;
      _notify();
      rethrow;
    }
  }

  Future<void> openFirewall() async {
    final api = _api;
    if (api == null || firewallBusy) return;
    firewallBusy = true;
    _notify();
    try {
      await api.openFirewall();
      refreshNetSoon();
    } finally {
      firewallBusy = false;
      _notify();
    }
  }

  Future<void> approve(String id, List<String> scopes, bool remember) async {
    final api = _api;
    if (api == null) return;
    await api.approve(id, scopes, remember);
    await refreshNow();
  }

  Future<void> deny(String id) async {
    final api = _api;
    if (api == null) return;
    await api.deny(id);
    await refreshNow();
  }

  Future<void> revoke(String id) async {
    final api = _api;
    if (api == null) return;
    await api.revoke(id);
    await refreshNow();
  }

  Future<void> saveScopes(String id, List<String> scopes) async {
    final api = _api;
    if (api == null) return;
    await api.setScopes(id, scopes);
    await refreshNow();
  }

  Future<void> setPassword(String password) async {
    final api = _api;
    if (api == null) return;
    await api.setPassword(password);
    await refreshNow();
  }

  Future<void> clearPassword() async {
    final api = _api;
    if (api == null) return;
    await api.clearPassword();
    await refreshNow();
  }

  Future<void> disconnectHost() async {
    final api = _api;
    if (api == null) return;
    await api.disconnectHost();
    await refreshNow();
  }

  Future<PairPayload> fetchPair({bool refresh = false}) async {
    final api = _api;
    if (api == null) throw DesktopApiException('The gateway is not running', code: 'stopped');
    return api.pair(refresh: refresh);
  }

  Future<PairPayload> newPairCode() async {
    final api = _api;
    if (api == null) throw DesktopApiException('The gateway is not running', code: 'stopped');
    return api.newPairCode();
  }

  // ---- log -------------------------------------------------------------------

  void _addLog(String line, {bool err = false}) {
    final clean = line.replaceAll(RegExp(r'\x1B\[[0-9;]*[A-Za-z]'), '').trimRight();
    if (clean.isEmpty) return;
    logs.add(clean);
    if (logs.length > _maxLogLines) logs.removeRange(0, logs.length - _maxLogLines);
    _notify();
  }

  void clearLogs() {
    logs.clear();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopPolling();
    final proc = _process;
    if (proc != null) {
      // The gateway is a child of this window; do not leave it behind.
      unawaited(DesktopPlatform.killTree(proc.pid));
    }
    _outSub?.cancel();
    _errSub?.cancel();
    _api?.close();
    super.dispose();
  }
}
