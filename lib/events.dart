import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api.dart';
import 'models.dart';
import 'tls_pins.dart';

/// Connection state of the live events stream (GET /api/events, SSE).
enum EventsState {
  /// Not started yet (or disposed).
  idle,

  /// First connection attempt.
  connecting,

  /// The stream is open: updates arrive as events instead of polling.
  live,

  /// The stream dropped and we are retrying with a backoff.
  reconnecting,

  /// The gateway does not offer /api/events (older version): keep polling.
  unsupported,

  /// The device was revoked (401 / device.revoked).
  revoked,
}

class SessionUpdatedEvent {
  const SessionUpdatedEvent({
    required this.projectId,
    required this.sessionId,
    this.headEntryId,
    this.totalEntries,
  });

  final String projectId;
  final String sessionId;
  final String? headEntryId;
  final int? totalEntries;
}

class EventsQueueEvent {
  const EventsQueueEvent({required this.projectId, required this.sessionId, required this.queue});

  final String projectId;
  final String sessionId;
  final QueuePayload queue;
}

/// One Server-Sent Events connection per [ApiClient], shared by the screens.
///
/// The gateway sends `hello` (with a stream id), then `control.status`,
/// `session.updated`, `queue`, `sessions.changed` and `device.revoked`.
/// After `hello` the client posts its current focus (the open session) with
/// POST /api/events/focus, and re-sends it after every reconnect.
/// A watchdog treats a stream that has been silent for longer than 55 s
/// (heartbeats come every 20 s) as dead and reconnects.
class GatewayEvents {
  GatewayEvents(this.client, {http.Client Function()? sseClientFactory})
      : _newSseClient = sseClientFactory ?? createTrustedHttpClient;

  final ApiClient client;
  final http.Client Function() _newSseClient;

  final ValueNotifier<EventsState> state = ValueNotifier<EventsState>(EventsState.idle);

  final StreamController<SessionUpdatedEvent> _sessionUpdated = StreamController<SessionUpdatedEvent>.broadcast();
  final StreamController<ControlStatus> _controlStatus = StreamController<ControlStatus>.broadcast();
  final StreamController<EventsQueueEvent> _queue = StreamController<EventsQueueEvent>.broadcast();
  final StreamController<String?> _sessionsChanged = StreamController<String?>.broadcast();
  final StreamController<void> _revoked = StreamController<void>.broadcast();

  Stream<SessionUpdatedEvent> get sessionUpdated => _sessionUpdated.stream;
  Stream<ControlStatus> get controlStatus => _controlStatus.stream;
  Stream<EventsQueueEvent> get queue => _queue.stream;
  Stream<String?> get sessionsChanged => _sessionsChanged.stream;
  Stream<void> get revoked => _revoked.stream;

  bool get isLive => state.value == EventsState.live;
  bool get isUnsupported => state.value == EventsState.unsupported;

  http.Client? _sse;
  Timer? _watchdog;
  bool _started = false;
  bool _loopRunning = false;
  bool _disposed = false;
  bool _everLive = false;
  String? _streamId;
  String? _focusProjectId;
  String? _focusSessionId;
  String? _sentFocus;
  int _attempt = 0;
  DateTime _lastFrameAt = DateTime.now();

  /// Opens the stream (idempotent). Screens call this on init.
  void start() {
    if (_started || _disposed) return;
    _started = true;
    unawaited(_connectLoop());
  }

  /// Opens the stream again after it stopped on a revoke (device.revoked /
  /// 401). Called when the user reconnects from the "Disconnected on the PC"
  /// state; without it the client sends nothing to the PC after Stop.
  void restart() {
    if (_disposed || _loopRunning) return;
    state.value = EventsState.connecting;
    unawaited(_connectLoop());
  }

  /// Tells the gateway which session this device is looking at right now.
  /// `null` / empty clears the focus (e.g. back on the chat list).
  Future<void> focus(String? projectId, String? sessionId) async {
    final pid = (projectId ?? '').trim();
    final sid = (sessionId ?? '').trim();
    _focusProjectId = pid.isEmpty ? null : pid;
    _focusSessionId = sid.isEmpty ? null : sid;
    // _sendFocus() compares the full key (stream id + focus): unchanged values
    // are not re-posted, a new session or a new stream id is.
    await _sendFocus();
  }

  bool isFocusedOn(String projectId, String sessionId) =>
      _focusProjectId == projectId && _focusSessionId == sessionId;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _watchdog?.cancel();
    _watchdog = null;
    try {
      _sse?.close();
    } catch (_) {}
    _sse = null;
    if (!_sessionUpdated.isClosed) _sessionUpdated.close();
    if (!_controlStatus.isClosed) _controlStatus.close();
    if (!_queue.isClosed) _queue.close();
    if (!_sessionsChanged.isClosed) _sessionsChanged.close();
    if (!_revoked.isClosed) _revoked.close();
    state.dispose();
  }

  Future<void> _connectLoop() async {
    if (_loopRunning) return;
    _loopRunning = true;
    try {
      await _connectLoopBody();
    } finally {
      _loopRunning = false;
    }
  }

  Future<void> _connectLoopBody() async {
    while (!_disposed) {
      final st = state.value;
      if (st == EventsState.unsupported || st == EventsState.revoked) return;
      state.value = _everLive ? EventsState.reconnecting : EventsState.connecting;
      final sse = _newSseClient();
      _sse = sse;
      try {
        final req = http.Request('GET', client.absolute('/api/events'));
        req.headers.addAll({
          ...client.authHeaders,
          'Accept': 'text/event-stream',
          'Cache-Control': 'no-cache',
        });
        final res = await sse.send(req).timeout(const Duration(seconds: 15));
        if (_disposed) return;
        if (res.statusCode == 401) {
          _markRevoked();
          return;
        }
        if (res.statusCode == 404 || res.statusCode == 403 || res.statusCode == 501) {
          // Older gateway (or a device without the "view" scope): keep polling.
          state.value = EventsState.unsupported;
          return;
        }
        if (res.statusCode != 200) {
          throw ApiException('Bridge error ${res.statusCode}', res.statusCode);
        }
        _streamId = null;
        _sentFocus = null;
        _everLive = true;
        _attempt = 0;
        _lastFrameAt = DateTime.now();
        state.value = EventsState.live;
        _watchdog?.cancel();
        _watchdog = Timer.periodic(const Duration(seconds: 5), (_) => _checkStale());

        String? eventName;
        final data = StringBuffer();
        final lines = res.stream.transform(utf8.decoder).transform(const LineSplitter());
        await for (final line in lines) {
          if (_disposed) break;
          _lastFrameAt = DateTime.now();
          if (line.isEmpty) {
            if (data.isNotEmpty) _dispatch(eventName ?? 'message', data.toString());
            eventName = null;
            data.clear();
            continue;
          }
          if (line.startsWith(':')) continue; // heartbeat comment
          if (line.startsWith('event:')) {
            eventName = line.substring(6).trim();
            continue;
          }
          if (line.startsWith('data:')) {
            var v = line.substring(5);
            if (v.startsWith(' ')) v = v.substring(1);
            if (data.isNotEmpty) data.write('\n');
            data.write(v);
          }
        }
      } catch (_) {
        // Network error, timeout, connection closed mid-stream: reconnect below.
      } finally {
        _watchdog?.cancel();
        _watchdog = null;
        _streamId = null;
        _sse = null;
        try {
          sse.close();
        } catch (_) {}
      }
      if (_disposed) return;
      final after = state.value;
      if (after == EventsState.unsupported || after == EventsState.revoked) return;
      _attempt++;
      final delayMs = const [1000, 2000, 4000, 8000][(_attempt - 1).clamp(0, 3)];
      state.value = EventsState.reconnecting;
      await Future<void>.delayed(Duration(milliseconds: delayMs));
    }
  }

  void _checkStale() {
    if (_disposed || state.value != EventsState.live) return;
    if (DateTime.now().difference(_lastFrameAt) > const Duration(seconds: 55)) {
      // Heartbeats stopped: drop the socket so the loop reconnects.
      try {
        _sse?.close();
      } catch (_) {}
    }
  }

  void _markRevoked() {
    if (_disposed) return;
    if (state.value == EventsState.revoked) return;
    state.value = EventsState.revoked;
    if (!_revoked.isClosed) _revoked.add(null);
    try {
      _sse?.close();
    } catch (_) {}
  }

  Future<void> _sendFocus() async {
    final sid = _streamId;
    if (_disposed || sid == null || state.value != EventsState.live) return;
    final pid = _focusSessionId == null ? '' : (_focusProjectId ?? '');
    final ssid = _focusSessionId ?? '';
    final key = '$sid|$pid|$ssid';
    if (_sentFocus == key) return;
    _sentFocus = key;
    try {
      await client.eventsFocus(streamId: sid, projectId: pid, sessionId: ssid);
    } catch (_) {
      _sentFocus = null; // the next hello / focus call retries
    }
  }

  void _dispatch(String name, String raw) {
    if (_disposed) return;
    Map<String, dynamic>? j;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) j = decoded;
    } catch (_) {}
    if (j == null) return;
    switch (name) {
      case 'hello':
        _streamId = j['streamId']?.toString();
        _sentFocus = null;
        unawaited(_sendFocus());
        break;
      case 'control.status':
        if (!_controlStatus.isClosed) _controlStatus.add(ControlStatus.fromJson(j));
        break;
      case 'session.updated':
        if (!_sessionUpdated.isClosed) {
          _sessionUpdated.add(SessionUpdatedEvent(
            projectId: '${j['projectId'] ?? ''}',
            sessionId: '${j['sessionId'] ?? ''}',
            headEntryId: j['headEntryId']?.toString(),
            totalEntries: j['totalEntries'] is num ? (j['totalEntries'] as num).toInt() : null,
          ));
        }
        break;
      case 'queue':
        final q = j['queue'];
        if (q is Map && !_queue.isClosed) {
          _queue.add(EventsQueueEvent(
            projectId: '${j['projectId'] ?? ''}',
            sessionId: '${j['sessionId'] ?? ''}',
            queue: QueuePayload.fromJson(Map<String, dynamic>.from(q)),
          ));
        }
        break;
      case 'sessions.changed':
        if (!_sessionsChanged.isClosed) _sessionsChanged.add(j['projectId']?.toString());
        break;
      case 'device.revoked':
        _markRevoked();
        break;
      default:
        break;
    }
  }
}
