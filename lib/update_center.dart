import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'updater.dart';

/// Timestamp of the last successful or failed check (kept for diagnostics and
/// backward compatibility with older app versions).
const String kUpdateLastCheckKey = 'update_checked_at';

typedef UpdateCheckFn = Future<UpdateCheckResult> Function({String? currentVersion});
typedef CurrentVersionFn = Future<String> Function();

/// App-wide update state shared by the connect screen, the Home/Session menu
/// and the Home update banner.
///
/// [main] calls [checkAtStartup] once per process. The startup check always
/// asks the release feed (it is not skipped because of a recent timestamp), so
/// a release published between two launches shows up right away. The check is
/// silent: network errors keep the previous state and are never shown as a
/// blocking error. A manual **Check for updates** goes through [checkNow] and
/// refreshes the same state.
class UpdateCenter extends ChangeNotifier {
  UpdateCenter({UpdateCheckFn? check, CurrentVersionFn? currentVersion})
      : _check = check ?? checkForUpdates,
        _currentVersionFn = currentVersion ?? UpdateService.currentVersion;

  static final UpdateCenter instance = UpdateCenter();

  final UpdateCheckFn _check;
  final CurrentVersionFn _currentVersionFn;

  String _currentVersion = '';
  ReleaseInfo? _available;
  bool _checking = false;
  bool _startupStarted = false;
  String? _lastError;
  DateTime? _lastCheckedAt;
  Future<UpdateCheckResult>? _inFlight;
  Future<void>? _startupFuture;

  /// Installed app version without the build number (empty until resolved).
  String get currentVersion => _currentVersion;

  /// Newer release found by the last successful check, or null.
  ReleaseInfo? get available => _available;
  bool get hasUpdate => _available != null;
  bool get checking => _checking;
  String? get lastError => _lastError;
  DateTime? get lastCheckedAt => _lastCheckedAt;

  /// Automatic startup check: runs at most once per app process. Later calls
  /// return the same future (or complete immediately).
  Future<void> checkAtStartup(SharedPreferences prefs) {
    final running = _startupFuture;
    if (running != null) return running;
    if (_startupStarted) return Future<void>.value();
    _startupStarted = true;
    // checkNow never throws (errors are returned in the result).
    final f = checkNow(prefs).then<void>((_) {});
    _startupFuture = f;
    return f;
  }

  /// Runs a fresh check now and updates [available]/[currentVersion].
  /// If a check is already running (e.g. the startup one), both callers share
  /// that check and its result.
  Future<UpdateCheckResult> checkNow(SharedPreferences prefs) {
    final running = _inFlight;
    if (running != null) return running;
    final f = _perform(prefs);
    _inFlight = f;
    _checking = true;
    notifyListeners();
    f.whenComplete(() {
      if (identical(_inFlight, f)) {
        _inFlight = null;
        _checking = false;
        notifyListeners();
      }
    });
    return f;
  }

  Future<UpdateCheckResult> _perform(SharedPreferences prefs) async {
    var ver = _currentVersion;
    if (ver.isEmpty) {
      try {
        ver = await _currentVersionFn();
      } catch (_) {
        ver = '0.0.0';
      }
      if (ver.isEmpty) ver = '0.0.0';
      if (_currentVersion != ver) {
        _currentVersion = ver;
        notifyListeners();
      }
    }
    UpdateCheckResult r;
    try {
      r = await _check(currentVersion: ver);
    } catch (_) {
      r = UpdateCheckResult(
        currentVersion: ver,
        error: 'Update check failed. Check the internet connection.',
      );
    }
    _currentVersion = r.currentVersion.isNotEmpty ? r.currentVersion : ver;
    _lastCheckedAt = DateTime.now();
    _lastError = r.error;
    // A network error must not hide an update that was already found; a
    // successful "up to date" answer clears the indicator.
    if (r.error == null) _available = r.release;
    try {
      await prefs.setInt(kUpdateLastCheckKey, _lastCheckedAt!.millisecondsSinceEpoch);
    } catch (_) {}
    notifyListeners();
    return r;
  }

  @visibleForTesting
  void seedForTests({String currentVersion = '', ReleaseInfo? available}) {
    _currentVersion = currentVersion;
    _available = available;
    _checking = false;
    _lastError = null;
    notifyListeners();
  }

  @visibleForTesting
  void resetForTests() {
    _currentVersion = '';
    _available = null;
    _checking = false;
    _startupStarted = false;
    _lastError = null;
    _lastCheckedAt = null;
    _inFlight = null;
    _startupFuture = null;
    notifyListeners();
  }
}
