import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'updater.dart';

/// Timestamp of the last successful or failed check (kept for diagnostics and
/// backward compatibility with older app versions).
const String kUpdateLastCheckKey = 'update_checked_at';

/// Last release found to be newer than the installed app, cached so the
/// "Update available" highlight appears the moment the swipe menu opens —
/// even before a network check finishes (or when it fails).
const String kUpdateCachedReleaseKey = 'update_available_v1';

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
///
/// Opening a swipe menu calls [refreshIfStale]: the cached release lights the
/// indicator immediately and a stale answer is silently re-checked (after a
/// failure the retry happens much sooner than after a successful check).
///
/// [startPeriodic] arms a background timer that repeats the automatic check
/// every [periodicInterval] (4 hours) while the app is running. The periodic
/// check obeys the same automatic-update-checks switch as the startup check
/// and the menu refresh.
class UpdateCenter extends ChangeNotifier {
  UpdateCenter({
    UpdateCheckFn? check,
    CurrentVersionFn? currentVersion,
    this.freshFor = defaultFreshFor,
    this.retryAfterError = defaultRetryAfterError,
    this.periodicInterval = defaultPeriodicInterval,
    this.playBuild = kPlayBuild,
  })  : _defaultCheck = check ?? checkForUpdates,
        _defaultCurrentVersion = currentVersion ?? UpdateService.currentVersion {
    _check = _defaultCheck;
    _currentVersionFn = _defaultCurrentVersion;
  }

  static final UpdateCenter instance = UpdateCenter();

  /// A successful check is reused for this long when the menu is opened.
  static const Duration defaultFreshFor = Duration(minutes: 5);

  /// After a failed check the next menu open retries much sooner.
  static const Duration defaultRetryAfterError = Duration(seconds: 10);

  /// While the app is running, automatic checks repeat with this period.
  static const Duration defaultPeriodicInterval = Duration(hours: 4);

  final UpdateCheckFn _defaultCheck;
  final CurrentVersionFn _defaultCurrentVersion;

  /// How long a successful check is reused when the menu is opened.
  final Duration freshFor;

  /// How soon the next menu open retries after a failed check.
  final Duration retryAfterError;

  /// How often [startPeriodic] runs the automatic check (default 4 hours).
  final Duration periodicInterval;

  /// Play Store build: Google Play delivers updates, so the app never checks
  /// GitHub Releases and never offers an APK download or install.
  final bool playBuild;
  late UpdateCheckFn _check;
  late CurrentVersionFn _currentVersionFn;

  String _currentVersion = '';
  ReleaseInfo? _available;
  bool _checking = false;
  bool _startupStarted = false;
  String? _lastError;
  DateTime? _lastCheckedAt;
  Future<UpdateCheckResult>? _inFlight;
  Future<void>? _startupFuture;
  Timer? _periodicTimer;
  bool _disposed = false;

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

  /// Arms the periodic automatic check: every [periodicInterval] (4 hours)
  /// it asks the release feed, unless automatic update checks are turned off
  /// in Settings (the same switch as the startup check). The timer is armed
  /// regardless of the switch, so turning the switch back on resumes the
  /// periodic checks without restarting the app. Safe to call repeatedly.
  void startPeriodic(SharedPreferences prefs) {
    if (_periodicTimer != null || _disposed) return;
    _periodicTimer = Timer.periodic(periodicInterval, (_) => _periodicTick(prefs));
  }

  /// Stops the periodic check armed by [startPeriodic].
  void stopPeriodic() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
  }

  Future<void> _periodicTick(SharedPreferences prefs) async {
    if (_disposed || _checking) return;
    if (!AppSettings.updateCheckOnStartup(prefs)) return;
    // checkNow never throws (errors are returned in the result) and shares an
    // in-flight request if a menu refresh or a manual check is already running.
    await checkNow(prefs);
  }

  /// Called when a menu with the update row opens (swipe menu / burger menu).
  /// Puts the cached release on screen right away and silently refreshes the
  /// state when the previous answer is stale. Automatic network checks only
  /// run while automatic update checks are enabled in Settings.
  Future<void> refreshIfStale(SharedPreferences prefs) async {
    await _applyCachedReleaseIfVersionKnown(prefs);
    if (!AppSettings.updateCheckOnStartup(prefs)) return;
    final running = _inFlight;
    if (running != null) {
      await running;
      return;
    }
    final last = _lastCheckedAt;
    if (last != null) {
      final wait = _lastError == null ? freshFor : retryAfterError;
      if (DateTime.now().difference(last) < wait) return;
    }
    await checkNow(prefs);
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
    if (playBuild) {
      // Updates come from Google Play; nothing to check or download here.
      return UpdateCheckResult(currentVersion: ver);
    }
    // Show the last found update immediately while the network request is
    // still in flight (or if it is going to fail).
    _applyCachedRelease(prefs, ver);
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
    // successful "up to date" answer clears the indicator and the cache.
    if (r.error == null) {
      _available = r.release;
      await _writeCache(prefs, r.release);
    }
    try {
      await prefs.setInt(kUpdateLastCheckKey, _lastCheckedAt!.millisecondsSinceEpoch);
    } catch (_) {}
    notifyListeners();
    return r;
  }

  Future<void> _applyCachedReleaseIfVersionKnown(SharedPreferences prefs) async {
    if (_available != null) return;
    var ver = _currentVersion;
    if (ver.isEmpty) {
      try {
        ver = await _currentVersionFn();
      } catch (_) {
        return;
      }
      if (ver.isEmpty) return;
      if (_currentVersion != ver) {
        _currentVersion = ver;
        notifyListeners();
      }
    }
    _applyCachedRelease(prefs, ver);
  }

  void _applyCachedRelease(SharedPreferences prefs, String currentVersion) {
    if (playBuild || _available != null) return;
    final cached = _readCachedRelease(prefs);
    if (cached == null || cached.version.isEmpty) return;
    if (!isNewerVersion(cached.version, currentVersion)) return;
    _available = cached;
    notifyListeners();
  }

  ReleaseInfo? _readCachedRelease(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(kUpdateCachedReleaseKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map) return ReleaseInfo.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {}
    return null;
  }

  Future<void> _writeCache(SharedPreferences prefs, ReleaseInfo? release) async {
    try {
      if (release == null) {
        await prefs.remove(kUpdateCachedReleaseKey);
      } else {
        await prefs.setString(kUpdateCachedReleaseKey, jsonEncode(release.toJson()));
      }
    } catch (_) {}
  }

  @visibleForTesting
  void configureForTests({UpdateCheckFn? check, CurrentVersionFn? currentVersion}) {
    _check = check ?? _defaultCheck;
    _currentVersionFn = currentVersion ?? _defaultCurrentVersion;
  }

  @visibleForTesting
  void seedForTests({String currentVersion = '', ReleaseInfo? available}) {
    _currentVersion = currentVersion;
    _available = available;
    _checking = false;
    _lastError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopPeriodic();
    super.dispose();
  }

  @visibleForTesting
  void resetForTests() {
    stopPeriodic();
    _disposed = false;
    _check = _defaultCheck;
    _currentVersionFn = _defaultCurrentVersion;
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
