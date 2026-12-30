import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n.dart';

import 'api.dart';
import 'app_settings.dart';
import 'auto_compact.dart';
import 'chat_prefs.dart';
import 'events.dart';
import 'models.dart';
import 'notifications.dart';

/// What happened to a session between two session-list snapshots.
enum SessionNoticeKind {
  /// The agent started (or resumed) a turn.
  working,

  /// The agent is waiting for an approval (elicitation card in Bionic).
  approval,

  /// The approval was answered elsewhere (on the PC or from a notification).
  approvalCleared,

  /// A turn completed normally.
  finished,

  /// A turn was interrupted / stopped.
  stopped,

  /// A turn ended with an error head.
  error,
}

/// Points at one session: the notification tap / "Open" action carries this.
class SessionRef {
  const SessionRef(this.projectId, this.sessionId);

  final String projectId;
  final String sessionId;
}

/// The bits of a session the notification rules need.
class SessionSnap {
  const SessionSnap({
    required this.projectId,
    required this.sessionId,
    required this.title,
    required this.status,
    required this.headType,
    required this.updatedAt,
    this.preview,
    this.contextTokens,
  });

  final String projectId;
  final String sessionId;
  final String title;
  final String status;
  final String headType;
  final int updatedAt;
  final String? preview;

  /// Current size of the session context (tokens), when the harness reports it.
  final int? contextTokens;

  bool get isIdle => status == 'idle';

  bool get isWorking => status == 'working';
  bool get isAwaitingApproval => status == 'awaiting_approval';
}

class SessionTransition {
  const SessionTransition(this.kind, this.session);

  final SessionNoticeKind kind;
  final SessionSnap session;
}

String sessionKey(String projectId, String sessionId) => '$projectId\u0000$sessionId';

/// Stable notification slot for one session's alert (far above the reserved
/// ids of the foreground-service and "disconnected" notifications).
int sessionNotificationId(String sessionId) {
  var h = 0x811c9dc5;
  for (final c in sessionId.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0x7fffffff;
  }
  return 10000 + (h % 1000000000);
}

const int kServiceNotificationId = 8787;
const int kDisconnectedNotificationId = 8788;
const int kTestNotificationId = 8789;

/// All main sessions (sub-agent sessions are skipped: the parent reports the
/// whole run for them).
Map<String, SessionSnap> buildSessionSnapshot(
  List<ProjectInfo> projects,
  Map<String, SessionsPayload> payloads,
) {
  final out = <String, SessionSnap>{};
  for (final p in projects) {
    final payload = payloads[p.id];
    if (payload == null) continue;
    for (final s in payload.sessions) {
      if ((s.parentSessionId ?? '').isNotEmpty) continue;
      final title = s.title.trim();
      out[sessionKey(p.id, s.id)] = SessionSnap(
        projectId: p.id,
        sessionId: s.id,
        title: title.isEmpty ? 'New chat' : title,
        status: s.status,
        headType: s.headType ?? '',
        updatedAt: s.updatedAt,
        preview: s.preview,
        contextTokens: s.contextTokens,
      );
    }
  }
  return out;
}

/// Compares two snapshots and lists what should be announced. Pure function so
/// the wording of the rules stays unit-testable.
List<SessionTransition> diffSessionSnapshots(
  Map<String, SessionSnap> old,
  Map<String, SessionSnap> next,
) {
  final out = <SessionTransition>[];
  for (final e in next.entries) {
    final prev = old[e.key];
    final cur = e.value;
    if (prev == null) continue;

    if (!prev.isAwaitingApproval && cur.isAwaitingApproval) {
      out.add(SessionTransition(SessionNoticeKind.approval, cur));
      continue;
    }
    if (prev.isAwaitingApproval && !cur.isAwaitingApproval) {
      // Answered on the PC or from the notification: the approval alert goes
      // away. Whether the agent keeps working or stops is reported by the
      // following transitions (working -> idle gives "finished"/"stopped").
      out.add(SessionTransition(SessionNoticeKind.approvalCleared, cur));
      continue;
    }
    if (!prev.isWorking && cur.isWorking) {
      out.add(SessionTransition(SessionNoticeKind.working, cur));
      continue;
    }
    if (prev.isWorking && cur.status == 'idle') {
      // "working" is a 15-minute recency heuristic in the gateway: a long
      // silent run flips to idle without anything happening. A real finish
      // writes a new entry (updatedAt / headType change).
      if (cur.updatedAt == prev.updatedAt && cur.headType == prev.headType) continue;
      final ht = cur.headType.toLowerCase();
      final kind = ht == 'error'
          ? SessionNoticeKind.error
          : ht == 'interrupted'
              ? SessionNoticeKind.stopped
              : SessionNoticeKind.finished;
      out.add(SessionTransition(kind, cur));
    }
  }
  return out;
}

/// Turns the shared SSE stream into local Android notifications:
///
///  * "Agent is working" with a Stop button while a turn runs in background;
///  * "Approval needed" with the approval choices as buttons (Approve / Deny);
///  * "Agent finished" / "Agent stopped" / "Agent error" when the turn ends;
///  * a persistent foreground-service notification ("Connected to the PC") that
///    keeps the SSE stream alive while the app is in the background;
///  * "Disconnected" when the PC stops remote control.
///
/// Session states come from the session list (refreshed on `sessions.changed`;
/// the Bionic gateway pushes it whenever the session database changes), the
/// pending approval details come from `control.status`.
class NotificationCenter with WidgetsBindingObserver {
  NotificationCenter({
    required this.client,
    required this.prefs,
    required this.hostname,
    PhNotifications? notifications,
  }) : _notif = notifications ?? PhNotifications.instance;

  /// The center attached to the signed-in session (owned by HostHub, or by
  /// HomeScreen when it is mounted standalone).
  static NotificationCenter? current;

  /// Every started center keyed by the host base URL. With multi-host several
  /// centers run at once: one global notification action handler looks up the
  /// `host` key of the tapped payload and routes it to the right PC.
  static final Map<String, NotificationCenter> _registry = {};

  static void _dispatchAction(Map<String, dynamic> raw) {
    final host = raw['host']?.toString() ?? '';
    final center = (host.isNotEmpty ? _registry[host] : null) ?? current;
    if (center != null) unawaited(center._onAction(raw));
  }

  /// Foreground-service coordinator: one Android service notification covers
  /// every connected PC ("PocketHarness · 2 PCs" + one line per PC).
  static final Map<String, NotificationCenter> _fgsWanted = {};
  static final Map<String, String> _fgsBodies = {};
  static NotificationCenter? _fgsOwner;
  static bool _fgsOn = false;
  static bool _fgsStarting = false;
  static String _fgsShownTitle = '';
  static String _fgsShownBody = '';

  static void _syncFgs() {
    final n = _fgsWanted.length;
    if (n == 0) {
      final owner = _fgsOwner;
      final wasOn = _fgsOn;
      final starting = _fgsStarting;
      _fgsOwner = null;
      _fgsOn = false;
      _fgsStarting = false;
      _fgsShownTitle = '';
      _fgsShownBody = '';
      if (wasOn && !starting && owner != null) unawaited(owner._notif.stopService());
      return;
    }
    final owner = _fgsWanted.values.first;
    final title = n > 1 ? L10n.t('PocketHarness · {0} PCs').replaceAll('{0}', '$n') : 'PocketHarness';
    final body = n == 1
        ? (_fgsBodies[_fgsWanted.keys.first] ?? '')
        : _fgsWanted.entries
            .map((e) => _fgsBodies[e.key] ?? '')
            .where((s) => s.isNotEmpty)
            .join('\n');
    if (_fgsOn) {
      if (title == _fgsShownTitle && body == _fgsShownBody) {
        _fgsOwner = owner;
        return;
      }
      _fgsOwner = owner;
      _fgsShownTitle = title;
      _fgsShownBody = body;
      unawaited(owner._notif.updateService(title: title, body: body));
      return;
    }
    if (_fgsStarting) return;
    _fgsStarting = true;
    _fgsOwner = owner;
    unawaited(owner._notif.startService(title: title, body: body).then((ok) {
      _fgsStarting = false;
      final stillWanted = _fgsWanted.isNotEmpty && identical(_fgsOwner, owner);
      if (!ok || !stillWanted) {
        if (ok && !stillWanted) unawaited(owner._notif.stopService());
        if (identical(_fgsOwner, owner)) {
          _fgsOwner = null;
          _fgsOn = false;
          _fgsShownTitle = '';
          _fgsShownBody = '';
        }
        if (_fgsWanted.isNotEmpty) _syncFgs();
        return;
      }
      _fgsOn = true;
      _fgsShownTitle = title;
      _fgsShownBody = body;
      _syncFgs();
    }));
  }

  static void _leaveService(String key) {
    final had = _fgsWanted.remove(key) != null;
    _fgsBodies.remove(key);
    if (!had) return;
    _syncFgs();
  }

  final ApiClient client;
  final SharedPreferences prefs;
  final String hostname;
  final PhNotifications _notif;

  final StreamController<SessionRef> _openRequests = StreamController<SessionRef>.broadcast();

  /// Fires when a notification tap asks to open a specific session.
  Stream<SessionRef> get openRequests => _openRequests.stream;

  final List<StreamSubscription<dynamic>> _subs = [];
  Map<String, SessionSnap> _snapshot = {};
  ControlStatus? _control;
  PendingApproval? _pending;
  String _pendingSessionId = '';

  /// sessionId -> key of the approval alert currently shown for it.
  final Map<String, String> _approvalNotified = {};

  /// Session keys whose "Agent is working" alert is currently shown.
  final Set<String> _workingNotified = {};

  /// Sessions that already ran /compact since their context last dropped below
  /// the threshold (guards against repeating the command every snapshot).
  final Set<String> _autoCompactDone = {};

  /// Retry time for a failed /compact attempt, per session key.
  final Map<String, DateTime> _autoCompactRetry = {};

  Timer? _debounce;
  bool _refreshing = false;
  bool _refreshQueued = false;
  bool _foreground = true;
  bool _started = false;
  bool _revoked = false;

  bool get _shouldNotify =>
      AppSettings.notificationsEnabled(prefs) && (!AppSettings.notifyOnlyInBackground(prefs) || !_foreground);

  /// Muted chats keep approval and finished alerts but drop "Agent is working".
  bool _mutedFor(String projectId, String sessionId) =>
      projectId.isNotEmpty && sessionId.isNotEmpty && ChatPrefsStore.isMuted(prefs, projectId, sessionId);

  /// Called after the mute switch of a chat is flipped: a running "Agent is
  /// working" alert goes away when muted and comes back when unmuted.
  void muteChanged(String projectId, String sessionId) {
    if (!_started) return;
    final key = sessionKey(projectId, sessionId);
    final s = _snapshot[key];
    if (_mutedFor(projectId, sessionId)) {
      if (_workingNotified.remove(key)) unawaited(_notif.cancel(sessionNotificationId(sessionId)));
      return;
    }
    if (s != null && s.isWorking && s.status != 'awaiting_approval') _notifyWorking(s);
  }

  // ---- Lifecycle of the center ------------------------------------------------

  Future<void> start() async {
    if (_started) return;
    _started = true;
    current = this;
    _registry[client.baseUrl] = this;
    final ls = WidgetsBinding.instance.lifecycleState;
    _foreground = ls == null || ls == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _notif.setActionHandler(_dispatchAction);
    final ev = client.events;
    ev.state.addListener(_onEventsState);
    _subs.add(ev.sessionsChanged.listen((_) => _scheduleRefresh()));
    _subs.add(ev.controlStatus.listen(_onControlStatus));
    ev.start();
    _onEventsState();
    unawaited(_maybeAskPermission());
    unawaited(_consumePending());
    await _refresh(silent: true);
  }

  void dispose() {
    if (!_started) return;
    _started = false;
    if (identical(_registry[client.baseUrl], this)) _registry.remove(client.baseUrl);
    if (current == this) current = _registry.isEmpty ? null : _registry.values.last;
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _debounce = null;
    client.events.state.removeListener(_onEventsState);
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    // Another host may still be connected: keep the shared action handler.
    if (_registry.isEmpty) _notif.setActionHandler(null);
    if (!_openRequests.isClosed) _openRequests.close();
    _stopService();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_started) return;
    if (state == AppLifecycleState.resumed) {
      if (!_foreground) {
        _foreground = true;
        unawaited(_consumePending());
        unawaited(_notif.cancel(kDisconnectedNotificationId));
        unawaited(_refresh(silent: true));
      }
      return;
    }
    if ((state == AppLifecycleState.paused || state == AppLifecycleState.hidden) && _foreground) {
      _foreground = false;
      // Capture what is running right now (a turn that finishes before the
      // next refresh is then still seen as working -> idle).
      unawaited(_refresh(silent: true));
      _reannounce();
    }
  }

  /// Called after the user flips a switch in the settings sheet.
  void applySettingsChanged() {
    if (!_started) return;
    if (!AppSettings.notificationsEnabled(prefs)) {
      _clearAlerts();
    } else if (!_foreground) {
      _reannounce();
    }
    if (!AppSettings.backgroundConnection(prefs)) {
      _stopService();
    } else {
      _syncService();
    }
  }

  // ---- Permission ---------------------------------------------------------------

  Future<void> _maybeAskPermission() async {
    if (AppSettings.notificationsAsked(prefs) || !AppSettings.notificationsEnabled(prefs)) return;
    try {
      final has = await _notif.hasPermission();
      await AppSettings.setNotificationsAsked(prefs, true);
      if (!has) await _notif.requestPermission();
    } catch (_) {
      // Channel missing (tests / non-Android): notifications stay off.
    }
  }

  // ---- Events ---------------------------------------------------------------------

  void _onEventsState() {
    if (!_started) return;
    final st = client.events.state.value;
    if (st == EventsState.revoked) {
      _revoked = true;
      _clearAlerts();
      _stopService();
      if (_shouldNotify) {
        unawaited(_notif.show(
          id: kDisconnectedNotificationId,
          title: 'Disconnected from $hostname',
          body: 'Remote control was stopped on the PC. Tap to open PocketHarness and reconnect.',
          payload: {'kind': 'open', 'host': client.baseUrl},
        ));
      }
      return;
    }
    if (st == EventsState.live) {
      final wasRevoked = _revoked;
      _revoked = false;
      _syncService();
      if (wasRevoked) {
        unawaited(_notif.cancel(kDisconnectedNotificationId));
        unawaited(_refresh(silent: true));
      }
      return;
    }
    if (st == EventsState.unsupported) _stopService();
  }

  void _onControlStatus(ControlStatus st) {
    if (!_started) return;
    _control = st;
    _syncService();
    if (!st.usable) return;
    final sid = st.composer?.sessionId ?? '';
    final pending = st.pending;
    final prevSid = _pendingSessionId;
    if (pending == null || sid.isEmpty) {
      _pending = null;
      _pendingSessionId = '';
      if (prevSid.isNotEmpty) _resolveApproval(prevSid);
      return;
    }
    _pending = pending;
    _pendingSessionId = sid;
    final snap = _snapshotOf(sid);
    if (snap != null && snap.isAwaitingApproval) {
      _showApprovalAlert(sessionId: sid, snap: snap, pending: pending, key: 'p:${pending.signature}');
    } else {
      // The session list has not caught up yet: refresh it soon.
      _scheduleRefresh(delay: const Duration(milliseconds: 150));
    }
  }

  void _scheduleRefresh({Duration delay = const Duration(milliseconds: 400)}) {
    if (!_started) return;
    _debounce?.cancel();
    _debounce = Timer(delay, () {
      _debounce = null;
      unawaited(_refresh());
    });
  }

  // ---- Session list snapshots ------------------------------------------------------

  Future<void> _refresh({bool silent = false}) async {
    if (!_started || _revoked) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    try {
      final projects = await client.projects();
      final payloads = <String, SessionsPayload>{};
      await Future.wait(projects.map((p) async {
        try {
          payloads[p.id] = await client.sessions(p.id, includeTransient: false);
        } catch (_) {
          // One broken project must not drop the others.
        }
      }));
      if (!_started || _revoked) return;
      if (projects.isNotEmpty && payloads.isEmpty) return;
      final next = buildSessionSnapshot(projects, payloads);
      final prev = _snapshot;
      _snapshot = next;
      if (!silent) {
        for (final t in diffSessionSnapshots(prev, next)) {
          _applyTransition(t);
        }
      }
      _checkAutoCompact();
      if (!_foreground) _reannounce();
    } on ApiException catch (e) {
      // 401 means the PC revoked this device: the SSE stream reports it and
      // stops all traffic. Anything else keeps the last snapshot.
      if (e.statusCode == 401) return;
    } catch (_) {
      // Offline / timeout: the next change event retries.
    } finally {
      _refreshing = false;
      if (_refreshQueued && _started) {
        _refreshQueued = false;
        _scheduleRefresh(delay: const Duration(milliseconds: 200));
      }
    }
  }

  /// Re-announces whatever is relevant right now (after leaving the app, after
  /// toggling notifications back on): running turns and pending approvals.
  void _reannounce() {
    if (!_started || _revoked || !_shouldNotify) return;
    if (AppSettings.notifyWorking(prefs)) {
      for (final s in _snapshot.values) {
        if (s.isWorking && !_workingNotified.contains(sessionKey(s.projectId, s.sessionId))) {
          if (!_mutedFor(s.projectId, s.sessionId)) _notifyWorking(s);
        }
      }
    }
    for (final s in _snapshot.values) {
      if (!s.isAwaitingApproval) continue;
      final p = _pendingSessionId == s.sessionId ? _pending : null;
      _showApprovalAlert(
        sessionId: s.sessionId,
        snap: s,
        pending: p,
        key: p != null ? 'p:${p.signature}' : 'awaiting',
      );
    }
  }

  void _applyTransition(SessionTransition t) {
    final s = t.session;
    final key = sessionKey(s.projectId, s.sessionId);
    switch (t.kind) {
      case SessionNoticeKind.approval:
        _workingNotified.remove(key);
        if (_shouldNotify && AppSettings.notifyApproval(prefs)) {
          final p = _pendingSessionId == s.sessionId ? _pending : null;
          _showApprovalAlert(
            sessionId: s.sessionId,
            snap: s,
            pending: p,
            key: p != null ? 'p:${p.signature}' : 'awaiting',
          );
        }
        break;
      case SessionNoticeKind.approvalCleared:
        _resolveApproval(s.sessionId);
        break;
      case SessionNoticeKind.working:
        _notifyWorking(s);
        break;
      case SessionNoticeKind.finished:
      case SessionNoticeKind.stopped:
      case SessionNoticeKind.error:
        final hadWorking = _workingNotified.remove(key);
        final hadApproval = _approvalNotified.remove(s.sessionId) != null;
        if (_shouldNotify && AppSettings.notifyFinished(prefs)) {
          _showFinishedAlert(s, t.kind);
        } else if (hadWorking || hadApproval) {
          unawaited(_notif.cancel(sessionNotificationId(s.sessionId)));
        }
        break;
    }
  }

  // ---- Notification content ---------------------------------------------------------

  void _notifyWorking(SessionSnap s) {
    if (!_shouldNotify || !AppSettings.notifyWorking(prefs)) return;
    if (_mutedFor(s.projectId, s.sessionId)) return;
    final key = sessionKey(s.projectId, s.sessionId);
    if (_workingNotified.contains(key)) return;
    _workingNotified.add(key);
    final actions = <PhNotificationAction>[];
    if (client.can('send') && client.harnessCan('interrupt')) {
      actions.add(PhNotificationAction(id: 'stop', label: L10n.t('Stop'), payload: {'kind': 'working', 'host': client.baseUrl}));
    }
    unawaited(_notif.show(
      id: sessionNotificationId(s.sessionId),
      title: L10n.t('Agent is working'),
      body: s.title,
      bigText: s.title,
      actions: actions,
      payload: {'kind': 'working', 'host': client.baseUrl, 'projectId': s.projectId, 'sessionId': s.sessionId},
    ));
  }

  void _showApprovalAlert({
    required String sessionId,
    SessionSnap? snap,
    PendingApproval? pending,
    required String key,
  }) {
    if (!_shouldNotify || !AppSettings.notifyApproval(prefs)) return;
    final existing = _approvalNotified[sessionId];
    if (existing == key) return;
    final p = pending ?? (_pendingSessionId == sessionId ? _pending : null);
    final projectId = snap?.projectId ?? _projectOf(sessionId);
    if (projectId == null || projectId.isEmpty) return;
    final sessionTitle = snap?.title ?? '';
    final headline = (p != null && p.title.isNotEmpty) ? p.title : L10n.t('The agent is waiting for your approval');
    final details = <String>[];
    if (p != null) {
      if (p.question.isNotEmpty) {
        details.add(p.question);
      } else if (p.description.isNotEmpty) {
        details.add(p.description);
      }
    }
    if (sessionTitle.isNotEmpty) details.add(sessionTitle);
    final big = details.isEmpty ? headline : '$headline\n${details.join('\n')}';

    final actions = <PhNotificationAction>[];
    if (p != null && client.can('send') && client.harnessCan('approvals')) {
      for (var i = 0; i < p.choices.length && i < 3; i++) {
        final choice = p.choices[i];
        if (choice.trim().isEmpty) continue;
        actions.add(PhNotificationAction(
          id: 'choice_$i',
          label: _shorten(choice, 28),
          payload: {'label': choice},
        ));
      }
      // Inline reply: the typed text becomes the free-form answer to the
      // approval (Bionic opens the detail box through the last choice).
      if (actions.length < 4 && p.choices.isNotEmpty && client.can('send')) {
        final replyChoice = _freeFormChoice(p.choices);
        actions.add(PhNotificationAction(
          id: 'reply',
          label: L10n.t('Reply…'),
          payload: {'label': replyChoice},
          reply: true,
        ));
      }
      // "Always allow": allow this request and switch the session's shell
      // mode to allowAll (needs the admin scope and a harness with shellMode).
      if (client.can('admin') && client.harnessCan('shellMode')) {
        final always = _alwaysAllowChoice(p.choices);
        if (always != null) {
          actions.add(PhNotificationAction(
            id: 'always_allow',
            label: L10n.t('Always allow'),
            payload: {'label': always},
          ));
        }
      }
    }

    _approvalNotified[sessionId] = key;
    _workingNotified.remove(sessionKey(projectId, sessionId));
    unawaited(_notif.show(
      id: sessionNotificationId(sessionId),
      title: L10n.t('Approval needed'),
      body: headline,
      bigText: big,
      actions: actions,
      payload: {'kind': 'approval', 'host': client.baseUrl, 'projectId': projectId, 'sessionId': sessionId},
      silentUpdate: existing != null,
    ));
  }

  void _showFinishedAlert(SessionSnap s, SessionNoticeKind kind) {
    final title = switch (kind) {
      SessionNoticeKind.error => 'Agent error',
      SessionNoticeKind.stopped => 'Agent stopped',
      _ => 'Agent finished',
    };
    final preview = (s.preview ?? '').trim();
    final big = preview.isEmpty ? s.title : '${s.title}\n$preview';
    unawaited(_notif.show(
      id: sessionNotificationId(s.sessionId),
      title: title,
      body: s.title,
      bigText: big,
      payload: {'kind': 'finished', 'host': client.baseUrl, 'projectId': s.projectId, 'sessionId': s.sessionId},
    ));
  }

  void _resolveApproval(String sessionId) {
    if (_approvalNotified.remove(sessionId) != null) {
      unawaited(_notif.cancel(sessionNotificationId(sessionId)));
    }
  }

  void _clearAlerts() {
    _approvalNotified.clear();
    _workingNotified.clear();
    _pending = null;
    _pendingSessionId = '';
    unawaited(_notif.cancelAllAlerts());
  }

  // ---- Foreground service ("Connected to PC") ----------------------------------------

  void _syncService() {
    if (!_started) return;
    final key = client.baseUrl;
    final want = !_revoked && AppSettings.backgroundConnection(prefs) && client.events.isLive;
    if (!want) {
      _stopService();
      return;
    }
    final body = _serviceBody();
    _fgsWanted[key] = this;
    _fgsBodies[key] = body;
    _syncFgs();
  }

  void _stopService() {
    _leaveService(client.baseUrl);
  }

  String _serviceBody() {
    final host = hostname.trim().isNotEmpty
        ? hostname.trim()
        : (Uri.tryParse(client.baseUrl)?.host ?? client.baseUrl);
    var s = L10n.t('Connected to $host');
    final c = _control;
    if (c != null && c.usable) {
      if (c.pending != null) {
        s += L10n.t(' · approval needed');
      } else if (c.composer?.isInterrupt == true) {
        s += L10n.t(' · agent is working');
      }
    }
    return s;
  }

  // ---- Actions (tap / buttons) ---------------------------------------------------------

  Future<void> _consumePending() async {
    if (!_started) return;
    try {
      final pending = await _notif.consumePending();
      for (final m in pending) {
        await _onAction(m);
      }
    } catch (_) {}
  }

  Future<void> _onAction(Map<String, dynamic> raw) async {
    if (!_started) return;
    String s(String k) => raw[k]?.toString() ?? '';
    final action = s('action');
    final kind = s('kind');
    final projectId = s('projectId');
    final sessionId = s('sessionId');
    final notifId = int.tryParse(s('notifId'));

    if (action == 'open' || kind == 'open') {
      if (projectId.isNotEmpty && sessionId.isNotEmpty) {
        _openRequests.add(SessionRef(projectId, sessionId));
      } else if (notifId != null && notifId != kDisconnectedNotificationId) {
        unawaited(_notif.cancel(notifId));
      }
      return;
    }

    if (kind == 'approval' && (action.startsWith('choice_') || action == 'reply' || action == 'always_allow')) {
      if (!client.can('send')) return;
      final pid = projectId.isNotEmpty ? projectId : (_projectOf(sessionId) ?? '');
      final label = s('label');
      final replyText = s('replyText').trim();
      if (pid.isEmpty || sessionId.isEmpty) return;
      if ((action == 'reply') && replyText.isEmpty) return;
      if (label.isEmpty) return;
      final body = <String, dynamic>{
        'projectId': pid,
        'sessionId': sessionId,
        'label': label,
      };
      if (action == 'reply') body['freeForm'] = replyText;
      final res = await client.controlPost('answer', body);
      if (!_started) return;
      if (res.ok) {
        if (action == 'always_allow' && client.can('admin') && client.harnessCan('shellMode')) {
          await client.controlPost('shell_mode', {
            'projectId': pid,
            'sessionId': sessionId,
            'mode': 'allowAll',
          });
        }
        _resolveApproval(sessionId);
        if (_pendingSessionId == sessionId) {
          _pending = null;
          _pendingSessionId = '';
        }
        _scheduleRefresh(delay: const Duration(milliseconds: 500));
      } else {
        // Keep the approval card in place, explain why the button did not work.
        unawaited(_notif.show(
          id: sessionNotificationId(sessionId),
          title: 'Approval not sent',
          body: res.freeFormRequired
              ? 'This approval needs a typed answer — open the chat.'
              : 'Open PocketHarness to answer the approval.',
          payload: {'kind': 'open', 'host': client.baseUrl, 'projectId': pid, 'sessionId': sessionId},
        ));
      }
      return;
    }

    if (kind == 'working' && action == 'stop') {
      if (!client.can('send') || !client.harnessCan('interrupt')) return;
      if (projectId.isEmpty || sessionId.isEmpty) return;
      _workingNotified.remove(sessionKey(projectId, sessionId));
      await client.controlPost('interrupt', {'projectId': projectId, 'sessionId': sessionId});
      _scheduleRefresh(delay: const Duration(milliseconds: 600));
    }
  }

  // ---- Auto-compact ------------------------------------------------------------------

  /// The user saved (or switched off) auto-compact for a session: forget any
  /// previous attempt and evaluate the latest snapshot right away.
  void autoCompactChanged(String projectId, String sessionId) {
    if (!_started) return;
    final key = sessionKey(projectId, sessionId);
    _autoCompactDone.remove(key);
    _autoCompactRetry.remove(key);
    _checkAutoCompact();
    // The snapshot of a just-opened session may be missing it: refresh silently.
    unawaited(_refresh(silent: true));
  }

  /// Sends `/compact` to every idle session whose context crossed its limit.
  void _checkAutoCompact() {
    if (!_started || _revoked) return;
    if (!client.can('send') || !client.harnessCan('slashCommands')) return;
    final configs = AutoCompactStore.all(prefs, client.baseUrl);

    // Re-arm sessions whose context dropped below the limit or that were
    // switched off.
    for (final key in _autoCompactDone.toList()) {
      final s = _snapshot[key];
      final cfg = configs[key];
      if (s == null || cfg == null || !AutoCompactStore.due(s.contextTokens, cfg)) {
        _autoCompactDone.remove(key);
      }
    }

    final now = DateTime.now();
    for (final e in configs.entries) {
      final key = e.key;
      final cfg = e.value;
      final s = _snapshot[key];
      if (s == null || !s.isIdle) continue; // wait until the turn is over
      if (!AutoCompactStore.due(s.contextTokens, cfg)) continue;
      if (_autoCompactDone.contains(key)) continue;
      final retryAt = _autoCompactRetry[key];
      if (retryAt != null && now.isBefore(retryAt)) continue;
      _autoCompactDone.add(key);
      unawaited(_runAutoCompact(s));
    }
  }

  Future<void> _runAutoCompact(SessionSnap s) async {
    final key = sessionKey(s.projectId, s.sessionId);
    final r = await client.controlPost('slash_command', {
      'projectId': s.projectId,
      'sessionId': s.sessionId,
      'command': 'compact',
    });
    if (!_started) return;
    if (r.ok) {
      _autoCompactRetry.remove(key);
      // The trigger lives in Bionic's UI: let the snapshot catch up a bit later.
      _scheduleRefresh(delay: const Duration(seconds: 2));
    } else {
      // Could not reach the control interface: allow another attempt in a minute.
      _autoCompactDone.remove(key);
      _autoCompactRetry[key] = DateTime.now().add(const Duration(seconds: 60));
    }
  }

  // ---- Helpers ----------------------------------------------------------------------

  SessionSnap? _snapshotOf(String sessionId) {
    for (final s in _snapshot.values) {
      if (s.sessionId == sessionId) return s;
    }
    return null;
  }

  String? _projectOf(String sessionId) => _snapshotOf(sessionId)?.projectId;

  /// Which choice opens the free-form "extra detail" box in Bionic.
  static String _freeFormChoice(List<String> choices) {
    for (final c in choices.reversed) {
      final l = c.toLowerCase();
      if (l.contains('other') || l.contains('tell') || l.contains('друг') || l.contains('инач') || l.contains('свой')) {
        return c;
      }
    }
    return choices.last;
  }

  /// The choice that means "allow always" (localised English / Russian).
  static String? _alwaysAllowChoice(List<String> choices) {
    for (final c in choices) {
      final l = c.toLowerCase();
      if ((l.contains('always') || l.contains('всегда')) && (l.contains('allow') || l.contains('approve') || l.contains('разреш') || l.contains('подтверд'))) {
        return c;
      }
    }
    return null;
  }

  static String _shorten(String s, int max) {
    final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length <= max ? t : '${t.substring(0, max - 1)}…';
  }
}
