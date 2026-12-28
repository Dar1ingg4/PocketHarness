import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'host_native.dart';

/// Connection state of the phone-as-host channel.
enum HostConnState { idle, connecting, connected, reconnecting, stoppedByPc, forbidden, offline }

/// Result of checking whether the current device token may act as a host.
class HostAuthResult {
  const HostAuthResult({
    required this.hasHostScope,
    this.unauthorized = false,
    this.transient = false,
    this.message,
  });

  final bool hasHostScope;

  /// The PC no longer accepts this device (stopped / revoked) — do not retry.
  final bool unauthorized;

  /// Network or server hiccup — try again after a short pause.
  final bool transient;
  final String? message;
}

/// Minimal socket surface the [HostService] needs (dart:io WebSocket or a test fake).
abstract class HostSocket {
  Stream<dynamic> get stream;

  /// WebSocket close code sent by the gateway once the stream is done
  /// (4001 = disconnected on the PC, 4000 = replaced by a newer connection).
  int? get closeCode => null;

  void send(String data);

  Future<void> close([int? code, String? reason]);
}

class _IoHostSocket implements HostSocket {
  _IoHostSocket(this._ws);

  final WebSocket _ws;

  @override
  Stream<dynamic> get stream => _ws;

  @override
  int? get closeCode => _ws.closeCode;

  @override
  void send(String data) => _ws.add(data);

  @override
  Future<void> close([int? code, String? reason]) => _ws.close(code, reason);
}

typedef HostSocketConnector = Future<HostSocket> Function(Uri uri, Map<String, String> headers);
typedef HostAuthProbe = Future<HostAuthResult> Function();
typedef HostRetryDelay = Duration Function(int attempt);

/// One command the PC sent to this phone, shown on the host screen.
class HostCommandEntry {
  HostCommandEntry({required this.at, required this.method, required this.ok, this.detail});

  final DateTime at;
  final String method;
  final bool ok;
  final String? detail;
}

/// Keeps the outgoing WebSocket to the gateway (`/api/host/ws`) alive and
/// executes the commands the PC agent sends: screenshot, ui_dump, tap, swipe,
/// type, key, shell, open_app, status.
///
/// The socket is opened by the phone, authenticated with the device token and
/// requires the "host" permission on the PC. When the PC stops this device
/// (Stop / Revoke), authentication fails and the service stops instead of
/// reconnecting forever; the user can tap Reconnect to try again.
class HostService extends ChangeNotifier {
  HostService({
    required this.client,
    required this.prefs,
    HostNativeApi? native,
    HostSocketConnector? connector,
    this.authProbe,
    HostRetryDelay? retryDelay,
  })  : _native = native ?? HostNative.instance,
        _connector = connector ?? _defaultConnect,
        _retryDelay = retryDelay ?? _defaultRetryDelay;

  final ApiClient client;
  final SharedPreferences prefs;
  final HostNativeApi _native;
  final HostSocketConnector _connector;

  /// Override of the token/scope check (tests). Null = ask the gateway.
  final HostAuthProbe? authProbe;
  final HostRetryDelay _retryDelay;

  HostConnState state = HostConnState.idle;
  String? message;
  HostStatus? permissions;
  final List<HostCommandEntry> log = [];

  bool _want = false;
  bool _disposed = false;
  bool _opening = false;
  int _attempt = 0;
  HostSocket? _socket;
  StreamSubscription<dynamic>? _sub;
  Timer? _retryTimer;

  static const List<String> capabilities = ['screenshot', 'ui', 'input', 'shell', 'open_app'];

  static Duration _defaultRetryDelay(int attempt) {
    const secs = [1, 2, 4, 8, 15];
    return Duration(seconds: secs[attempt < secs.length ? attempt : secs.length - 1]);
  }

  static Future<HostSocket> _defaultConnect(Uri uri, Map<String, String> headers) async {
    final ws = await WebSocket.connect(uri.toString(), headers: headers).timeout(const Duration(seconds: 10));
    return _IoHostSocket(ws);
  }

  /// True while the app wants to host (connecting, connected or retrying).
  bool get isActive =>
      state == HostConnState.connecting || state == HostConnState.connected || state == HostConnState.reconnecting;

  Future<HostAuthResult> _probe() async {
    final custom = authProbe;
    if (custom != null) return custom();
    try {
      final me = await client.authMe();
      client.applyAccess(me);
      return HostAuthResult(hasHostScope: client.can('host'));
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        return HostAuthResult(hasHostScope: false, unauthorized: true, message: e.message);
      }
      return HostAuthResult(hasHostScope: false, transient: true, message: e.message);
    } catch (e) {
      return HostAuthResult(hasHostScope: false, transient: true, message: '$e');
    }
  }

  Uri _wsUri() {
    final u = Uri.parse(client.baseUrl);
    return Uri(
      scheme: u.scheme == 'https' ? 'wss' : 'ws',
      host: u.host,
      port: u.hasPort ? u.port : null,
      path: '/api/host/ws',
    );
  }

  void _setState(HostConnState next, {String? detail}) {
    state = next;
    message = detail;
    if (!_disposed) notifyListeners();
  }

  /// Starts hosting: checks the token + "host" scope and opens the WebSocket.
  Future<void> start() async {
    if (_disposed) return;
    _want = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    _attempt = 0;
    if (_opening || _socket != null) return;
    await _open();
  }

  /// Stops hosting right now (the PC sees the phone disconnect) and ends
  /// screen sharing — the cast notification must not outlive hosting.
  Future<void> stop() async {
    _want = false;
    _retryTimer?.cancel();
    _retryTimer = null;
    _attempt = 0;
    final sub = _sub;
    final sock = _socket;
    _sub = null;
    _socket = null;
    if (state != HostConnState.idle) _setState(HostConnState.idle);
    // Tear the socket down without waiting: cancelling a subscription or
    // closing a socket can take a moment (or hang while the peer is gone),
    // and the UI must not block on it. Stale callbacks are ignored because
    // the listener only forwards events while its socket is still current.
    if (sub != null) {
      try { unawaited(sub.cancel()); } catch (_) {}
    }
    if (sock != null) {
      try { unawaited(sock.close(1000, 'Host stopped')); } catch (_) {}
    }
    await _stopScreenSharing();
  }

  /// Ends Android screen sharing (the media-projection foreground service)
  /// when it is still on, so the screen is never captured and the cast
  /// notification never stays behind after hosting stops.
  Future<void> _stopScreenSharing() async {
    if (permissions?.screen != true) return;
    try {
      await _native.stopScreen();
    } catch (_) {}
    await refreshPermissions(announce: false);
  }

  Future<void> _open() async {
    if (_disposed || !_want || _opening) return;
    _opening = true;
    _setState(_attempt == 0 ? HostConnState.connecting : HostConnState.reconnecting,
        detail: _attempt == 0 ? null : message);
    try {
      final auth = await _probe();
      if (_disposed || !_want) return;
      if (auth.unauthorized) {
        _want = false;
        _setState(HostConnState.stoppedByPc, detail: auth.message);
        unawaited(_stopScreenSharing());
        return;
      }
      if (auth.transient) {
        _scheduleRetry(auth.message ?? 'Cannot reach the PC');
        return;
      }
      if (!auth.hasHostScope) {
        _want = false;
        _setState(HostConnState.forbidden);
        unawaited(_stopScreenSharing());
        return;
      }
      final socket = await _connector(_wsUri(), {'Authorization': 'Bearer ${client.token}'});
      if (_disposed || !_want) {
        try { unawaited(socket.close(1000, 'Host stopped')); } catch (_) {}
        return;
      }
      _socket = socket;
      _attempt = 0;
      _sub = socket.stream.listen(
        (raw) {
          if (identical(socket, _socket)) _onMessage(raw);
        },
        onDone: () => _onClosed(socket),
        onError: (_) => _onClosed(socket),
        cancelOnError: false,
      );
      _setState(HostConnState.connected);
      try {
        permissions = await _native.status();
      } catch (_) {}
      _sendHello();
      if (!_disposed) notifyListeners();
    } catch (e) {
      if (_disposed || !_want) return;
      _scheduleRetry('$e');
    } finally {
      _opening = false;
    }
  }

  void _scheduleRetry(String reason) {
    if (_disposed || !_want) return;
    final delay = _retryDelay(_attempt);
    _attempt++;
    _setState(HostConnState.reconnecting, detail: reason);
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      if (_disposed || !_want) return;
      unawaited(_open());
    });
  }

  /// Gateway close codes that mean "do not come back on your own".
  static const int closeDisconnectedOnPc = 4001;
  static const int closeReplacedByNewer = 4000;

  void _onClosed(HostSocket socket) {
    if (!identical(socket, _socket)) return;
    final code = socket.closeCode;
    _socket = null;
    _sub = null;
    if (_disposed) return;
    if (_want && (code == closeDisconnectedOnPc || code == closeReplacedByNewer)) {
      // The PC ended hosting (Stop / disconnect) or a newer connection took
      // over: reconnect only when the user taps Reconnect, otherwise the
      // phone would fight the PC's decision in a loop.
      _want = false;
      _retryTimer?.cancel();
      _retryTimer = null;
      _setState(
        HostConnState.stoppedByPc,
        detail: code == closeReplacedByNewer
            ? 'Hosting was moved to a newer connection.'
            : 'Remote control was stopped on the PC.',
      );
      unawaited(_stopScreenSharing());
    } else if (_want) {
      _scheduleRetry('Connection to the PC was lost');
    } else if (state != HostConnState.idle) {
      _setState(HostConnState.idle);
    }
  }

  void _send(Map<String, dynamic> msg) {
    final sock = _socket;
    if (sock == null) return;
    try {
      sock.send(jsonEncode(msg));
    } catch (_) {}
  }

  void _sendHello() {
    final p = permissions;
    final name = prefs.getString('device_name') ?? 'Android phone';
    _send({
      'type': 'hello',
      'device': {
        'name': name,
        'model': p?.model ?? '',
        'android': p?.android ?? '',
        'platform': 'android',
      },
      'capabilities': capabilities,
      'permissions': {
        'screen': p?.screen ?? false,
        'accessibility': p?.accessibility ?? false,
        'shell': true,
      },
    });
  }

  /// Shows Android's screen-capture consent dialog; returns true when sharing
  /// started. The permission state is refreshed (and announced) afterwards.
  Future<bool> requestScreen() async {
    var ok = false;
    try {
      ok = await _native.requestScreen();
    } on HostNativeException catch (e) {
      _setState(state, detail: e.message);
      return false;
    }
    if (!ok) {
      await refreshPermissions();
      return false;
    }
    // The foreground service starts asynchronously: give it a moment to come up.
    for (var i = 0; i < 6; i++) {
      final st = await refreshPermissions();
      if (st?.screen == true) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return true;
  }

  Future<bool> stopScreen() async {
    var ok = false;
    try {
      ok = await _native.stopScreen();
    } on HostNativeException catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await refreshPermissions();
    return ok;
  }

  Future<bool> openAccessibilitySettings() async {
    try {
      return await _native.openAccessibilitySettings();
    } on HostNativeException catch (_) {
      return false;
    }
  }

  /// Opens the Android App info page where "Allow restricted settings" lives.
  Future<bool> openAppInfoSettings() async {
    try {
      return await _native.openAppInfoSettings();
    } on HostNativeException catch (_) {
      return false;
    }
  }

  /// Re-reads the permission status from Android and, when hosting, tells the
  /// PC about the change (so phone_status shows the fresh flags).
  Future<HostStatus?> refreshPermissions({bool announce = true}) async {
    HostStatus? next;
    try {
      next = await _native.status();
    } catch (_) {
      return permissions;
    }
    final prev = permissions;
    permissions = next;
    if (announce && state == HostConnState.connected) {
      final changed = prev == null ||
          prev.screen != next.screen ||
          prev.accessibility != next.accessibility ||
          prev.model != next.model;
      if (changed) _sendHello();
    }
    if (!_disposed) notifyListeners();
    return next;
  }

  void _onMessage(dynamic raw) {
    if (raw is! String) return;
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return;
    }
    if (decoded is! Map) return;
    final type = decoded['type'];
    if (type == 'ping') {
      _send({'type': 'pong', 't': decoded['t']});
      return;
    }
    if (type != null) return; // welcome / pong / other notifications
    final id = decoded['id'];
    final method = decoded['method'];
    if (id == null || method is! String || method.isEmpty) return;
    final rawParams = decoded['params'];
    final params = rawParams is Map ? Map<String, dynamic>.from(rawParams) : <String, dynamic>{};
    unawaited(_runCommand(id, method, params));
  }

  Future<void> _runCommand(dynamic id, String method, Map<String, dynamic> params) async {
    try {
      Map<String, dynamic> result;
      if (method == 'status') {
        final st = await _native.status();
        permissions = st;
        result = st.toMap();
      } else {
        final raw = await _native.command(method, params);
        result = Map<String, dynamic>.from(raw);
        final img = result['image'];
        if (img is List<int>) {
          // Screenshot bytes travel as base64 inside the JSON response.
          result['image'] = base64Encode(img);
        }
      }
      _send({'id': id, 'ok': true, 'result': result});
      _addLog(HostCommandEntry(at: DateTime.now(), method: method, ok: true));
    } on HostNativeException catch (e) {
      _send({'id': id, 'ok': false, 'error': {'code': e.code, 'message': e.message}});
      _addLog(HostCommandEntry(at: DateTime.now(), method: method, ok: false, detail: e.message));
    } catch (e) {
      _send({'id': id, 'ok': false, 'error': {'code': 'command_failed', 'message': '$e'}});
      _addLog(HostCommandEntry(at: DateTime.now(), method: method, ok: false, detail: '$e'));
    }
  }

  void _addLog(HostCommandEntry entry) {
    log.insert(0, entry);
    while (log.length > 40) {
      log.removeLast();
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _want = false;
    _retryTimer?.cancel();
    _retryTimer = null;
    final sub = _sub;
    final sock = _socket;
    _sub = null;
    _socket = null;
    try { unawaited(sub?.cancel()); } catch (_) {}
    try { unawaited(sock?.close(1000, 'Host closed')); } catch (_) {}
    if (permissions?.screen == true) {
      unawaited(_native.stopScreen().then((_) {}, onError: (_) {}));
    }
    super.dispose();
  }
}
