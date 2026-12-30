import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_settings.dart';
import '../auto_compact.dart';
import '../chat_prefs.dart';
import '../control_text.dart';
import '../drafts.dart';
import '../events.dart';
import '../host_hub.dart';
import '../models.dart';
import '../notification_center.dart';
import '../platform_native.dart';
import '../reconnect_flow.dart';
import '../theme.dart';
import '../update_center.dart';
import '../updater.dart';
import '../widgets/brand_logo.dart';
import '../widgets/limits_sheet.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/update_dialog.dart';
import 'diagnostics_screen.dart';
import 'search_screen.dart';
import 'session_screen.dart';

const String kNoProject = 'No Project';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.client, required this.prefs, this.hostname});

  final ApiClient client;
  final SharedPreferences prefs;
  final String? hostname;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  List<ProjectInfo> _projects = [];
  Map<String, SessionsPayload> _payloads = {};
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  final Set<String> _expanded = {};
  final Set<String> _showSub = {};
  final Map<String, int> _viewed = {};

  // Remote control: session currently showing a pending approval in Bionic.
  Timer? _controlTimer;
  bool _controlPolling = false;
  String? _pendingSessionId;
  bool _creatingChat = false;

  // Live events (SSE): pushes the composer status and session list changes.
  late final GatewayEvents _events;
  final List<StreamSubscription<dynamic>> _eventSubs = [];
  Timer? _sessionsDebounce;
  bool _reloadingList = false;

  // In-app updates: app-wide startup check state + installed app version.
  final UpdateCenter _updates = UpdateCenter.instance;
  String _dismissedUpdateVersion = '';
  String _appVersion = '';

  // Local notifications (agent finished / approval needed) live for the whole
  // signed-in session: with multi-host the hub owns the center (kept alive
  // while another PC is on screen); a standalone Home owns it itself.
  NotificationCenter? _notifCenter;
  StreamSubscription<SessionRef>? _notifOpenSub;
  HubHost? _hubHost;

  // "Disconnected on the PC" after Stop in the overlay: no traffic to the PC
  // until the user taps Reconnect (unless auto-reconnect is enabled in settings).
  bool _revoked = false;
  bool _reconnecting = false;
  bool _reconnectInFlight = false;
  bool _loadInFlight = false;
  Timer? _autoReconnectTimer;
  DateTime? _autoReconnectUntil;

  // Native quick access (widget / tile / shortcuts), share target and network.
  StreamSubscription<NativeLaunchRequest>? _launchSub;
  StreamSubscription<NativeSharePayload>? _shareSub;
  StreamSubscription<String>? _networkSub;

  // Wide layout (tablet / landscape): the chat list stays on the left and the
  // opened chat is embedded on the right instead of being pushed.
  String _selProjectId = '';
  String _selProjectName = '';
  SessionMeta? _selSession;
  String _selInitialText = '';
  List<UploadedFile> _selInitialFiles = const [];
  int _selNonce = 0;

  @override
  void initState() {
    super.initState();
    _loadViewed();
    _load();
    _bindEvents();
    _pollControl();
    _onEventsState();
    _updates.addListener(_onUpdateState);
    _initUpdates();
    _startNotifications();
    _bindNative();
    // A notification of a background PC switched the hub to this host: open
    // the session it asked for once the chat list is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pending = HostHub.instance.takePendingOpen(widget.client.baseUrl);
      if (pending != null) unawaited(_openSessionFromNotification(pending));
    });
  }

  void _startNotifications() {
    // Multi-host: the hub owns the notification center of every connected PC
    // and keeps it alive while the user switches between hosts.
    final hubHost = HostHub.instance.attachHome(widget.client, _openSessionFromNotification);
    if (hubHost != null) {
      _hubHost = hubHost;
      return;
    }
    final host = widget.hostname?.trim();
    final center = NotificationCenter(
      client: widget.client,
      prefs: widget.prefs,
      hostname: (host != null && host.isNotEmpty)
          ? host
          : (Uri.tryParse(widget.client.baseUrl)?.host ?? 'PC'),
    );
    _notifCenter = center;
    _notifOpenSub = center.openRequests.listen(_openSessionFromNotification);
    unawaited(center.start());
  }

  /// A notification tap / "Open" action: find the session in the loaded lists
  /// (refreshing them once if needed) and open its screen.
  Future<void> _openSessionFromNotification(SessionRef ref) async {
    if (!mounted || _revoked) return;
    ProjectInfo? findProject() {
      for (final p in _projects) {
        if (p.id == ref.projectId) return p;
      }
      return null;
    }

    SessionMeta? findSession() {
      final payload = _payloads[ref.projectId];
      if (payload == null) return null;
      for (final s in payload.sessions) {
        if (s.id == ref.sessionId) return s;
      }
      return null;
    }

    var project = findProject();
    var session = findSession();
    if (project == null || session == null) {
      await _load(silent: true);
      if (!mounted) return;
      project = findProject();
      session = findSession();
    }
    if (project == null || session == null) return;
    await _openSession(project.id, project.name, session);
  }

  void _bindNative() {
    _launchSub = NativePlatform.launches.listen(_handleLaunch);
    _shareSub = NativePlatform.shares.listen(_handleShare);
    _networkSub = NativePlatform.networkChanges.listen((_) {
      if (!mounted || _revoked) return;
      if (!_events.isLive) widget.client.events.restart();
      _load(silent: _projects.isNotEmpty);
    });
    unawaited(NativePlatform.consumeLaunch().then((r) {
      if (r != null && mounted) _handleLaunch(r);
    }));
    unawaited(NativePlatform.consumeShare().then((p) {
      if (p != null && mounted) _handleShare(p);
    }));
  }

  void _handleLaunch(NativeLaunchRequest req) {
    if (!mounted) return;
    switch (req.action) {
      case 'new_chat':
        _newChat();
        return;
      case 'search':
        _openSearch();
        return;
      case 'updates':
        _openUpdateFlow();
        return;
      default:
        if (req.sessionId.isNotEmpty) {
          _openSessionById(req.projectId, req.sessionId);
        } else if (req.action == 'open') {
          _openSearch();
        }
    }
  }

  Future<void> _openSessionById(
    String projectId,
    String sessionId, {
    String fallbackTitle = '',
    String initialText = '',
    List<UploadedFile> initialFiles = const [],
  }) async {
    if (!mounted || _revoked) return;
    ProjectInfo? project;
    SessionMeta? session;
    void find() {
      project = null;
      session = null;
      for (final p in _projects) {
        if (projectId.isNotEmpty && p.id != projectId) continue;
        final payload = _payloads[p.id];
        if (payload == null) continue;
        for (final s in payload.sessions) {
          if (s.id == sessionId) {
            project = p;
            session = s;
            return;
          }
        }
      }
    }
    find();
    if (project == null || session == null) {
      await _load(silent: true);
      if (!mounted) return;
      find();
    }
    if (project != null && session != null) {
      await _openSession(project!.id, project!.name, session!, initialText: initialText, initialAttachments: initialFiles);
      return;
    }
    if (projectId.isEmpty) return;
    final pname = _projects.where((p) => p.id == projectId).map((p) => p.name).firstOrNull ?? 'Chat';
    final meta = SessionMeta(
      id: sessionId,
      title: fallbackTitle.isEmpty ? 'Chat' : fallbackTitle,
      explicitName: false,
      updatedAt: 0,
      isTransient: false,
      isTemporary: false,
      hasUnread: false,
      queuedCount: 0,
      status: 'idle',
      childrenCount: 0,
    );
    await _openSession(projectId, pname, meta, initialText: initialText, initialAttachments: initialFiles);
  }

  Future<void> _openSearch() async {
    if (!mounted || _revoked) return;
    final res = await Navigator.of(context).push<SearchResult>(
      MaterialPageRoute(builder: (_) => SearchScreen(client: widget.client)),
    );
    if (res == null || !mounted) return;
    await _openSessionById(res.projectId, res.sessionId, fallbackTitle: res.title);
  }

  List<_ChatView> _shareTargets() {
    final prefs = ChatPrefsStore.all(widget.prefs);
    final out = <_ChatView>[];
    for (final p in _projects) {
      final payload = _payloads[p.id];
      if (payload == null) continue;
      for (final s in payload.sessions.where((s) => !s.isTransient)) {
        final pref = prefs[ChatPrefsStore.keyFor(p.id, s.id)];
        if (pref?.hidden == true) continue;
        final custom = (pref?.customTitle ?? '').trim();
        out.add(_ChatView(
          projectId: p.id,
          projectName: p.name,
          session: s,
          title: custom.isNotEmpty ? custom : (s.title.trim().isEmpty ? 'New chat' : s.title),
          pinned: pref?.pinned == true,
        ));
      }
    }
    out.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.session.updatedAt.compareTo(a.session.updatedAt);
    });
    return out;
  }

  Future<void> _handleShare(NativeSharePayload payload) async {
    if (!mounted) return;
    if (_revoked) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Connect to the PC first to send shared content')));
      return;
    }
    if (!_canSend) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This device is not allowed to send tasks')));
      return;
    }
    if (_projects.isEmpty && !_loading) await _load(silent: false);
    if (!mounted) return;
    final target = await showModalBottomSheet<_ShareTarget>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => _ShareTargetSheet(chats: _shareTargets()),
    );
    if (target == null || !mounted) return;
    final uploaded = <UploadedFile>[];
    if (payload.files.isNotEmpty) {
      if (!widget.client.can('userFiles') || !widget.client.harnessCan('attachments')) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This device is not allowed to attach files')));
      } else {
        for (final f in payload.files.take(8)) {
          try {
            final bytes = await f.readBytes();
            uploaded.add(await widget.client.uploadFile(name: f.name, bytes: bytes, mime: f.mime));
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not upload ${f.name}: $e')));
            }
          }
        }
      }
    }
    if (!mounted) return;
    var text = payload.text.trim();
    if (text.isEmpty && payload.subject.trim().isNotEmpty) text = payload.subject.trim();
    if (target.newChat) {
      await _newChat(initialText: text, initialAttachments: uploaded);
    } else {
      await _openSessionById(target.projectId, target.sessionId, fallbackTitle: target.title, initialText: text, initialFiles: uploaded);
    }
  }

  void _openDiagnostics() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DiagnosticsScreen(client: widget.client, prefs: widget.prefs)),
    );
  }

  /// Pushes the status snapshot to the home-screen widget and Quick Settings tile.
  void _pushQuickAccess() {
    final all = <_ChatView>[];
    if (!_revoked) {
      for (final p in _projects) {
        final payload = _payloads[p.id];
        if (payload == null) continue;
        for (final s in payload.sessions.where((s) => !s.isTransient)) {
          all.add(_ChatView(
            projectId: p.id,
            projectName: p.name,
            session: s,
            title: s.title.trim().isEmpty ? 'New chat' : s.title,
            pinned: false,
          ));
        }
      }
    }
    var working = 0;
    var approvals = 0;
    var done = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    _ChatView? focus;
    _ChatView? recent;
    for (final c in all) {
      final awaiting = c.session.isAwaitingApproval || c.session.id == _pendingSessionId;
      if (awaiting) {
        approvals++;
        focus ??= c;
      } else if (c.session.isWorking) {
        working++;
        focus ??= c;
      } else if (c.session.updatedAt > 0 && now - c.session.updatedAt < 2 * 3600 * 1000) {
        done++;
      }
      if (recent == null || c.session.updatedAt > recent.session.updatedAt) recent = c;
    }
    focus ??= recent;
    unawaited(NativePlatform.updateQuickAccess({
      'working': working,
      'approvals': approvals,
      'done': done,
      'title': focus?.title ?? 'PocketHarness',
      'projectId': focus?.projectId ?? '',
      'sessionId': focus?.session.id ?? '',
    }));
  }

  void _onUpdateState() {
    if (!mounted) return;
    final ver = _updates.currentVersion;
    setState(() {
      if (ver.isNotEmpty) _appVersion = ver;
    });
  }

  void _bindEvents() {
    _events = widget.client.events;
    _events.state.addListener(_onEventsState);
    _eventSubs.add(_events.controlStatus.listen((st) {
      if (!mounted) return;
      _applyControlStatus(st);
    }));
    _eventSubs.add(_events.sessionsChanged.listen((_) {
      if (!mounted || _loading) return;
      _sessionsDebounce?.cancel();
      _sessionsDebounce = Timer(const Duration(milliseconds: 350), _reloadSessions);
    }));
    _eventSubs.add(_events.revoked.listen((_) {
      if (mounted) _markRevoked();
    }));
    _events.start();
  }

  void _applyControlStatus(ControlStatus st) {
    if (!mounted) return;
    final pendingId = (st.available && st.active && st.pending != null) ? st.composer?.sessionId : null;
    if (pendingId != _pendingSessionId) setState(() => _pendingSessionId = pendingId);
    _pushQuickAccess();
  }

  // Polling is only the fallback when the live events stream is not available.
  void _onEventsState() {
    if (!mounted) return;
    final st = _events.state.value;
    if (st == EventsState.revoked) {
      _controlTimer?.cancel();
      _controlTimer = null;
      _markRevoked();
      return;
    }
    if (_revoked && (st == EventsState.connecting || st == EventsState.live)) {
      // The stream was restarted by a successful Reconnect elsewhere (e.g. on
      // the session screen): leave the disconnected state and reload.
      _cancelAutoReconnect();
      setState(() {
        _revoked = false;
        _reconnecting = false;
        _error = null;
        _loading = true;
      });
      _load();
      return;
    }
    if (_events.isLive) {
      _controlTimer?.cancel();
      _controlTimer = null;
    } else if (!_revoked) {
      _controlTimer ??= Timer.periodic(const Duration(seconds: 5), (_) => _pollControl());
    }
  }

  // The PC stopped remote control (■ Stop in the overlay). Stop every request
  // to the PC at once: otherwise the next successful poll lights the PC
  // overlay up again after ✕ Keep.
  void _markRevoked() {
    if (!mounted) return;
    _controlTimer?.cancel();
    _controlTimer = null;
    _sessionsDebounce?.cancel();
    _sessionsDebounce = null;
    final wasRevoked = _revoked;
    final changed = !_revoked || _projects.isNotEmpty || _error == null || _loading || _refreshing;
    if (changed) {
      setState(() {
        _revoked = true;
        _loading = false;
        _refreshing = false;
        _projects = [];
        _payloads = {};
        _pendingSessionId = null;
        _error = 'Remote control was stopped on the PC. Tap Reconnect to sign in again.';
      });
    }
    unawaited(StopHoldStore.mark(widget.prefs, widget.client.baseUrl));
    _pushQuickAccess();
    if (AppSettings.autoReconnectAfterStop(widget.prefs)) {
      if (!wasRevoked || _autoReconnectUntil == null) {
        _autoReconnectUntil = DateTime.now().add(const Duration(seconds: 75));
      }
      _scheduleAutoReconnect();
    }
  }

  // Light refresh of the project / session lists after a sessions.changed event.
  Future<void> _reloadSessions() async {
    if (_reloadingList || !mounted || _revoked) return;
    _reloadingList = true;
    try {
      final projects = await widget.client.projects();
      final results = await Future.wait(projects.map((p) => widget.client.sessions(p.id, includeTransient: true)));
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _payloads = {for (var i = 0; i < projects.length; i++) projects[i].id: results[i]};
        _error = null;
      });
      _pushQuickAccess();
    } on ApiException catch (e) {
      if (e.statusCode == 401) _markRevoked();
      // Otherwise keep the last good list; the next change or a refresh retries.
    } catch (_) {
      // Keep the last good list; the next change or a manual refresh retries.
    } finally {
      _reloadingList = false;
    }
  }

  Future<void> _initUpdates() async {
    if (_updates.currentVersion.isNotEmpty) {
      if (mounted) setState(() => _appVersion = _updates.currentVersion);
      return;
    }
    final ver = await UpdateService.currentVersion();
    if (!mounted) return;
    setState(() => _appVersion = _updates.currentVersion.isNotEmpty ? _updates.currentVersion : ver);
  }

  Future<void> _openUpdateFlow() async {
    final ver = _updates.currentVersion.isNotEmpty ? _updates.currentVersion : _appVersion;
    final rel = _updates.available;
    if (rel != null) {
      await showUpdateAvailable(context, release: rel, currentVersion: ver);
    } else {
      await runUpdateCheck(context, widget.prefs);
    }
  }

  @override
  void dispose() {
    _controlTimer?.cancel();
    _sessionsDebounce?.cancel();
    _autoReconnectTimer?.cancel();
    _updates.removeListener(_onUpdateState);
    _events.state.removeListener(_onEventsState);
    for (final s in _eventSubs) {
      s.cancel();
    }
    _eventSubs.clear();
    if (_hubHost != null) {
      HostHub.instance.detachHome(widget.client, _openSessionFromNotification);
      _hubHost = null;
    }
    _notifOpenSub?.cancel();
    _notifOpenSub = null;
    _notifCenter?.dispose();
    _notifCenter = null;
    _launchSub?.cancel();
    _shareSub?.cancel();
    _networkSub?.cancel();
    super.dispose();
  }

  Future<void> _pollControl() async {
    if (_controlPolling || !mounted || _revoked) return;
    _controlPolling = true;
    try {
      final st = await widget.client.controlStatus();
      if (!mounted) return;
      _applyControlStatus(st);
    } on ApiException catch (e) {
      if (e.statusCode == 401) _markRevoked();
      // Other failures: the list still works without remote control.
    } catch (_) {
      // The list still works without remote control.
    } finally {
      _controlPolling = false;
    }
  }

  bool get _canSend => widget.client.can('send') && widget.client.harnessCan('send') && !_accessRevoked;

  bool get _accessRevoked => _revoked;

  void _goToConnect({String? url}) {
    openConnectScreen(context, widget.prefs, widget.client, url: url);
  }

  void _openAppSettings() {
    showAppSettingsSheet(context, prefs: widget.prefs, onChanged: _onSettingsChanged);
  }

  void _onSettingsChanged() {
    if (!mounted || !_revoked) return;
    if (AppSettings.autoReconnectAfterStop(widget.prefs)) {
      _autoReconnectUntil = DateTime.now().add(const Duration(seconds: 75));
      _scheduleAutoReconnect(immediate: true);
    } else {
      _cancelAutoReconnect();
    }
  }

  void _scheduleAutoReconnect({bool immediate = false}) {
    if (_autoReconnectTimer != null || _reconnectInFlight) return;
    final until = _autoReconnectUntil;
    if (until != null && DateTime.now().isAfter(until)) return;
    _autoReconnectTimer = Timer(immediate ? const Duration(milliseconds: 250) : const Duration(seconds: 2), () {
      _autoReconnectTimer = null;
      if (!mounted || !_revoked) return;
      if (!AppSettings.autoReconnectAfterStop(widget.prefs)) return;
      final limit = _autoReconnectUntil;
      if (limit != null && DateTime.now().isAfter(limit)) return;
      // Only the screen in front talks to the PC: Home may sit behind an open
      // session whose own timer handles the reconnect.
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) {
        _scheduleAutoReconnect();
        return;
      }
      _reconnect(auto: true);
    });
  }

  void _cancelAutoReconnect() {
    _autoReconnectTimer?.cancel();
    _autoReconnectTimer = null;
  }

  /// Signs in again with the remembered device key (no password). Only runs
  /// on an explicit Reconnect tap, or automatically when that setting is on.
  Future<void> _reconnect({bool auto = false}) async {
    if (_reconnectInFlight) return;
    _reconnectInFlight = true;
    if (!auto) {
      _cancelAutoReconnect();
      if (mounted) setState(() => _reconnecting = true);
    }
    final result = await reloginWithSavedDevice(
      widget.prefs,
      baseUrl: widget.client.baseUrl,
      client: widget.client,
      httpClient: widget.client.httpClient,
    );
    _reconnectInFlight = false;
    if (!mounted) return;
    if (!result.approved) {
      if (auto) {
        _scheduleAutoReconnect();
      } else {
        setState(() => _reconnecting = false);
        final msg = result.error == 'password_required'
            ? 'The PC still does not let this device in. If access was revoked on the PC, tap “Change connection” and request it again with the password.'
            : 'Cannot reconnect: ${result.error ?? 'unknown error'}';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
      return;
    }
    _cancelAutoReconnect();
    final wasRevoked = _revoked;
    setState(() {
      _revoked = false;
      _reconnecting = false;
      _error = null;
      if (wasRevoked) _loading = true;
    });
    widget.client.events.restart();
    // A reconnect made on the session screen already reloads Home through
    // _onEventsState; only load here when this screen owned the reconnect.
    if (wasRevoked) await _load();
  }

  Future<void> _disconnect() async {
    await handleDisconnect(context, client: widget.client, prefs: widget.prefs);
  }

  Future<void> _newChat({String initialText = '', List<UploadedFile> initialAttachments = const []}) async {
    if (_creatingChat || !_canSend) return;
    setState(() => _creatingChat = true);
    final r = await widget.client.controlPost('new_chat', const {});
    if (!mounted) return;
    setState(() => _creatingChat = false);
    if (!r.ok || r.sessionId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(controlErrorText(r.error, fallback: 'Could not create a new chat'))),
      );
      return;
    }
    await _load(silent: true);
    if (!mounted) return;
    String pid = '';
    var pname = kNoProject;
    SessionMeta? found;
    for (final p in _projects) {
      final payload = _payloads[p.id];
      if (payload == null) continue;
      for (final s in payload.sessions) {
        if (s.id == r.sessionId) {
          pid = p.id;
          pname = p.name;
          found = s;
          break;
        }
      }
      if (found != null) break;
    }
    if (found == null) {
      final noProject = _projects.where((p) => p.name == kNoProject);
      if (noProject.isNotEmpty) pid = noProject.first.id;
      if (pid.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The new chat was created, but it is not in the list yet')),
        );
        return;
      }
      if (MediaQuery.sizeOf(context).width >= 840) {
        setState(() {
          _selProjectId = pid;
          _selProjectName = pname;
          _selSession = SessionMeta(
            id: r.sessionId,
            title: 'New chat',
            explicitName: false,
            updatedAt: DateTime.now().millisecondsSinceEpoch,
            isTransient: false,
            isTemporary: false,
            hasUnread: false,
            queuedCount: 0,
            status: 'idle',
            childrenCount: 0,
          );
          _selInitialText = initialText;
          _selInitialFiles = initialAttachments;
          _selNonce++;
        });
        widget.client.events.focus(pid, r.sessionId);
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SessionScreen(
              client: widget.client,
              prefs: widget.prefs,
              projectId: pid,
              projectName: pname,
              sessionId: r.sessionId,
              initialTitle: 'New chat',
              initialText: initialText,
              initialAttachments: initialAttachments,
            ),
          ),
        );
        if (mounted) widget.client.events.focus(null, null);
      }
    } else {
      await _openSession(pid, pname, found, initialText: initialText, initialAttachments: initialAttachments);
    }
    if (mounted) _load(silent: true);
  }

  void _loadViewed() {
    for (final key in widget.prefs.getKeys()) {
      if (key.startsWith('viewed:')) {
        final v = widget.prefs.getInt(key);
        if (v != null) _viewed[key.substring(7)] = v;
      }
    }
  }

  bool _isUnread(SessionMeta s) => s.hasUnread && _viewed[s.id] != s.updatedAt;

  Future<void> _markViewed(SessionMeta s) async {
    setState(() => _viewed[s.id] = s.updatedAt);
    await widget.prefs.setInt('viewed:${s.id}', s.updatedAt);
  }

  Future<void> _load({bool silent = false}) async {
    if (_revoked || _loadInFlight) return;
    _loadInFlight = true;
    try {
      if (silent) {
        setState(() => _refreshing = true);
      } else {
        setState(() {
          _loading = true;
          _error = null;
        });
      }
      try {
        try {
          // Refresh permission scopes (the PC admin may have changed them).
          widget.client.applyAccess(await widget.client.authMe());
        } catch (_) {
          // Older bridge without /api/auth/me: keep current scopes.
        }
        try {
          // Refresh harness adapter info + capabilities.
          await widget.client.health();
        } catch (_) {
          // Keep the capabilities from the initial connect.
        }
        final projects = await widget.client.projects();
        final results = await Future.wait(projects.map((p) => widget.client.sessions(p.id, includeTransient: true)));
        if (!mounted) return;
        final map = <String, SessionsPayload>{
          for (var i = 0; i < projects.length; i++) projects[i].id: results[i],
        };
        setState(() {
          _projects = projects;
          _payloads = map;
          _loading = false;
          _refreshing = false;
          _error = null;
          if (_expanded.isEmpty) {
            final named = projects.where((p) => p.name != kNoProject && p.sessionCount > 0).toList();
            if (named.isNotEmpty) _expanded.add(named.first.id);
          }
          final sel = _selSession;
          if (sel != null) {
            for (final s in map[_selProjectId]?.sessions ?? const <SessionMeta>[]) {
              if (s.id == sel.id) _selSession = s;
            }
          }
        });
        _pushQuickAccess();
      } catch (e) {
        if (!mounted) return;
        // The host was switched / the session ended: the client was closed on
        // purpose, so an in-flight request failing is not an error to show.
        if (widget.client.isClosed) return;
        if (e is ApiException && e.statusCode == 401) {
          // The device was disconnected on the PC (Stop in the overlay): drop the
          // stale list and stop all traffic until the user taps Reconnect.
          _markRevoked();
          return;
        }
        if (silent && _projects.isNotEmpty) {
          setState(() => _refreshing = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        } else {
          setState(() {
            _loading = false;
            _refreshing = false;
            _error = e.toString();
          });
        }
      }
    } finally {
      _loadInFlight = false;
    }
  }

  Future<void> _openSession(
    String projectId,
    String projectName,
    SessionMeta s, {
    String initialText = '',
    List<UploadedFile> initialAttachments = const [],
  }) async {
    await _markViewed(s);
    if (!mounted) return;
    if (MediaQuery.sizeOf(context).width >= 840) {
      setState(() {
        _selProjectId = projectId;
        _selProjectName = projectName;
        _selSession = s;
        _selInitialText = initialText;
        _selInitialFiles = initialAttachments;
        _selNonce++;
      });
      widget.client.events.focus(projectId, s.id);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionScreen(
          client: widget.client,
          prefs: widget.prefs,
          projectId: projectId,
          projectName: projectName,
          sessionId: s.id,
          initialTitle: s.title,
          initialText: initialText,
          initialAttachments: initialAttachments,
        ),
      ),
    );
    if (!mounted) return;
    widget.client.events.focus(null, null);
    _load(silent: true);
  }

  /// Swipe-left on a chat: rename, move to a project, pin or remove it from the list.
  Future<void> _chatActions(_ChatView c) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.drive_file_rename_outline_rounded, size: 20, color: BColor.dim),
              title: Text('Rename chat', style: TextStyle(fontSize: 14.5, color: BColor.text)),
              onTap: () => Navigator.of(ctx).pop('rename'),
            ),
            if (_canMoveChats)
              ListTile(
                key: const ValueKey('chat-action-move'),
                leading: Icon(Icons.drive_file_move_outline, size: 20, color: BColor.dim),
                title: Text('Move to project…', style: TextStyle(fontSize: 14.5, color: BColor.text)),
                onTap: () => Navigator.of(ctx).pop('move'),
              ),
            ListTile(
              leading: Icon(Icons.push_pin_outlined, size: 20, color: BColor.dim),
              title: Text(c.pinned ? 'Unpin' : 'Pin to top', style: TextStyle(fontSize: 14.5, color: BColor.text)),
              onTap: () => Navigator.of(ctx).pop('pin'),
            ),
            ListTile(
              leading: Icon(Icons.visibility_off_outlined, size: 20, color: BColor.red),
              title: Text('Remove from list', style: TextStyle(fontSize: 14.5, color: BColor.red)),
              subtitle: Text('Hidden on this phone; the chat stays on the PC', style: TextStyle(fontSize: 12, color: BColor.dim)),
              onTap: () => Navigator.of(ctx).pop('hide'),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'move') {
      await _moveChat(c);
      return;
    }
    if (action == 'pin') {
      await ChatPrefsStore.setPinned(widget.prefs, c.projectId, c.session.id, !c.pinned);
      if (mounted) setState(() {});
      return;
    }
    if (action == 'hide') {
      await ChatPrefsStore.setHidden(widget.prefs, c.projectId, c.session.id, true);
      if (mounted) setState(() {});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('“${c.title}” removed from the list'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await ChatPrefsStore.setHidden(widget.prefs, c.projectId, c.session.id, false);
            if (mounted) setState(() {});
          },
        ),
      ));
      return;
    }
    if (action == 'rename') {
      final ctrl = TextEditingController(text: c.title);
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: BColor.panel,
          title: const Text('Rename chat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 120,
            decoration: const InputDecoration(hintText: 'Chat title'),
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(92, 42)),
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (name == null || !mounted) return;
      await ChatPrefsStore.rename(widget.prefs, c.projectId, c.session.id, name);
      if (mounted) setState(() {});
    }
  }

  bool get _canMoveChats => _canSend && widget.client.harnessCan('moveSession');
  bool get _canCreateProjects => _canSend && widget.client.harnessCan('createProject');

  /// Move sheet: pick a destination project (or create a new one on the PC).
  Future<void> _moveChat(_ChatView c) async {
    if (!_canMoveChats) return;
    const newChoice = '__new_project__';
    final targets = _projects
        .where((p) => p.id != c.projectId && p.id != 'default-project-identifier')
        .toList();
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Move to project', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text)),
                    const SizedBox(height: 2),
                    Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: BColor.dim)),
                  ],
                ),
              ),
              if (targets.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                  child: Text('No other projects', style: TextStyle(fontSize: 13, color: BColor.muted)),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    children: [
                      for (final p in targets)
                        ListTile(
                          key: ValueKey('move-target-${p.id}'),
                          dense: true,
                          leading: Icon(Icons.folder_outlined, size: 20, color: BColor.dim),
                          title: Text(p.name == kNoProject ? 'No Project' : p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, color: BColor.text)),
                          onTap: () => Navigator.of(ctx).pop(p.id),
                        ),
                    ],
                  ),
                ),
              if (_canCreateProjects) ...[
                Divider(height: 1, color: BColor.border),
                ListTile(
                  key: const ValueKey('move-new-project'),
                  leading: Icon(Icons.create_new_folder_outlined, size: 20, color: BColor.accent),
                  title: Text('New project…', style: TextStyle(fontSize: 14.5, color: BColor.accent)),
                  onTap: () => Navigator.of(ctx).pop(newChoice),
                ),
              ],
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == newChoice) {
      final created = await _createProject(announce: false);
      if (created != null && mounted) await _moveChatTo(c, created);
      return;
    }
    final target = _projects.where((p) => p.id == choice).firstOrNull;
    if (target != null && mounted) await _moveChatTo(c, target);
  }

  /// Moves the chat on the PC, carries the phone-side prefs over to the new
  /// project/session id and refreshes the list.
  Future<void> _moveChatTo(_ChatView c, ProjectInfo target) async {
    if (!mounted || !_canMoveChats) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    var dialogOpen = true;
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: BColor.panel,
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 14),
              Text('Moving…', style: TextStyle(fontSize: 14.5, color: BColor.text)),
            ],
          ),
        ),
      ),
    ).whenComplete(() => dialogOpen = false));
    ControlResult r;
    try {
      r = await widget.client.moveSession(
        projectId: c.projectId,
        sessionId: c.session.id,
        targetProjectId: target.id,
      );
    } catch (e) {
      r = ControlResult(ok: false, error: '$e');
    } finally {
      if (dialogOpen && navigator.mounted) navigator.pop();
    }
    if (!mounted) return;
    if (!r.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(controlErrorText(r.error, fallback: 'Could not move the chat. Try again.')),
      ));
      return;
    }
    // The harness copies the chat under a new session id: carry pin/title/mute,
    // the unsent draft and the auto-compact setting over to the new key.
    final newSid = r.sessionId.isNotEmpty ? r.sessionId : c.session.id;
    await ChatPrefsStore.move(
      widget.prefs,
      fromProjectId: c.projectId,
      fromSessionId: c.session.id,
      toProjectId: target.id,
      toSessionId: newSid,
    );
    await DraftStore.move(
      widget.prefs,
      widget.client.baseUrl,
      fromProjectId: c.projectId,
      fromSessionId: c.session.id,
      toProjectId: target.id,
      toSessionId: newSid,
    );
    await AutoCompactStore.move(
      widget.prefs,
      widget.client.baseUrl,
      fromProjectId: c.projectId,
      fromSessionId: c.session.id,
      toProjectId: target.id,
      toSessionId: newSid,
    );
    if (!mounted) return;
    final targetLabel = target.name == kNoProject ? 'No Project' : target.name;
    final sourceLabel = c.projectName == kNoProject ? 'No Project' : c.projectName;
    setState(() {
      _expanded.add(target.id);
      if (_selSession?.id == c.session.id && _selProjectId == c.projectId) {
        _selProjectId = target.id;
        _selProjectName = target.name;
        _selNonce++;
      }
    });
    await _load(silent: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(r.sourceRetained
          ? 'Moved to “$targetLabel”, but the original chat stayed in “$sourceLabel”'
          : 'Moved to “$targetLabel”'),
    ));
  }

  /// Dialog to create a project on the PC; refreshes the list and returns it.
  Future<ProjectInfo?> _createProject({bool announce = true}) async {
    if (!_canCreateProjects) return null;
    final created = await showDialog<ProjectInfo>(
      context: context,
      builder: (_) => _NewProjectDialog(client: widget.client),
    );
    if (created == null || !mounted) return null;
    setState(() => _expanded.add(created.id));
    await _load(silent: true);
    if (!mounted) return created;
    if (announce) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Project “${created.name}” created')),
      );
    }
    return created;
  }

  void _openSettings() {
    showConnectionSheet(
      context,
      client: widget.client,
      prefs: widget.prefs,
      hostname: widget.hostname,
      onReconnect: () => _accessRevoked ? _reconnect() : _load(silent: true),
    );
  }

  void _closeMenu() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) _scaffoldKey.currentState!.closeDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final named = _projects.where((p) => p.name != kNoProject).toList();
    final chatPrefs = ChatPrefsStore.all(widget.prefs);
    final chats = <_ChatView>[];
    for (final p in _projects.where((p) => p.name == kNoProject)) {
      final payload = _payloads[p.id];
      if (payload == null) continue;
      for (final s in payload.sessions.where((s) => !s.isTransient)) {
        final pref = chatPrefs[ChatPrefsStore.keyFor(p.id, s.id)];
        if (pref?.hidden == true) continue;
        final custom = (pref?.customTitle ?? '').trim();
        chats.add(_ChatView(
          projectId: p.id,
          projectName: p.name,
          session: s,
          title: custom.isNotEmpty ? custom : (s.title.trim().isEmpty ? 'New chat' : s.title),
          pinned: pref?.pinned == true,
        ));
      }
    }
    chats.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.session.updatedAt.compareTo(a.session.updatedAt);
    });
    final wide = MediaQuery.sizeOf(context).width >= 840;

    final harness = widget.client.harnessName.isNotEmpty
        ? widget.client.harnessName
        : (widget.client.harnessId.isNotEmpty ? widget.client.harnessId : '');
    final subtitle = [widget.hostname ?? 'connected', if (harness.isNotEmpty) harness].join(' · ');

    return Scaffold(
      key: _scaffoldKey,
      drawer: AppMenuDrawer(
        client: widget.client,
        prefs: widget.prefs,
        hostname: widget.hostname,
        onClose: _closeMenu,
        onConnectionInfo: _openSettings,
        onGoToConnect: _goToConnect,
        onDisconnect: _disconnect,
        onShowSettings: _openAppSettings,
        onCheckUpdates: () => runUpdateCheck(context, widget.prefs),
        onShowLimits: () => showLimitsSheet(context, client: widget.client),
        onShowDiagnostics: _openDiagnostics,
        appVersion: _appVersion,
      ),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
      onDrawerChanged: (open) {
        // Opening the swipe menu: light the "Update available" row right away
        // from the cache and refresh a stale answer silently.
        if (open) unawaited(_updates.refreshIfStale(widget.prefs));
      },
      appBar: AppBar(
        toolbarHeight: 60,
        leading: IconButton(
          tooltip: tr(context, 'Menu'),
          icon: Icon(Icons.menu_rounded, color: BColor.dim),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        titleSpacing: 14,
        title: Row(
          children: [
            const BrandLogo(size: 30, radius: 8),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('PocketHarness', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: BColor.text)),
                  const SizedBox(height: 1),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: BColor.green, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: BColor.dim),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (!_revoked)
            IconButton(
              tooltip: tr(context, 'Search'),
              icon: const Icon(Icons.search_rounded),
              onPressed: _openSearch,
            ),
          if (_canSend)
            IconButton(
              tooltip: tr(context, 'New chat'),
              icon: const Icon(Icons.add_rounded),
              onPressed: _creatingChat ? null : _newChat,
            ),
          if (_refreshing)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(
              tooltip: tr(context, 'Refresh'),
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _accessRevoked ? _reconnect : () => _load(silent: _projects.isNotEmpty),
            ),
          IconButton(
            tooltip: tr(context, 'Connection'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: wide
          ? Row(
              children: [
                Expanded(
                  flex: 5,
                  child: RefreshIndicator(
                    color: BColor.accent,
                    backgroundColor: BColor.panel,
                    onRefresh: () => _accessRevoked ? _reconnect() : _load(silent: _projects.isNotEmpty),
                    child: _buildBody(named, chats),
                  ),
                ),
                VerticalDivider(width: 1, color: BColor.border),
                Expanded(flex: 7, child: _buildWideSession()),
              ],
            )
          : RefreshIndicator(
              color: BColor.accent,
              backgroundColor: BColor.panel,
              onRefresh: () => _accessRevoked ? _reconnect() : _load(silent: _projects.isNotEmpty),
              child: _buildBody(named, chats),
            ),
    );
  }

  Widget _buildWideSession() {
    final s = _selSession;
    if (s == null) {
      return Container(
        color: BColor.bg,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forum_outlined, size: 40, color: BColor.muted),
              const SizedBox(height: 12),
              Text('Select a chat to open it here', style: TextStyle(fontSize: 14, color: BColor.dim)),
            ],
          ),
        ),
      );
    }
    return SessionScreen(
      key: ValueKey('wide:$_selProjectId:${s.id}:$_selNonce'),
      client: widget.client,
      prefs: widget.prefs,
      projectId: _selProjectId,
      projectName: _selProjectName,
      sessionId: s.id,
      initialTitle: s.title,
      initialText: _selInitialText,
      initialAttachments: _selInitialFiles,
      embedded: true,
    );
  }

  Widget _buildBody(List<ProjectInfo> named, List<_ChatView> chats) {
    if (_loading && _projects.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(
            height: 380,
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (_error != null && _projects.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(28, 110, 28, 28),
        children: [
          Icon(
            _accessRevoked ? Icons.lock_outline_rounded : Icons.cloud_off_rounded,
            size: 40,
            color: _accessRevoked ? BColor.red : BColor.muted,
          ),
          const SizedBox(height: 14),
          Text(
            _accessRevoked ? 'Disconnected on the PC' : 'Cannot reach the bridge',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: BColor.dim),
          ),
          const SizedBox(height: 18),
          Center(
            child: FilledButton(
              key: const ValueKey('home-reconnect'),
              style: FilledButton.styleFrom(minimumSize: const Size(160, 44)),
              onPressed: _accessRevoked ? (_reconnecting ? null : _reconnect) : _load,
              child: _accessRevoked && _reconnecting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(_accessRevoked ? 'Reconnect' : 'Retry'),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton(
              onPressed: _goToConnect,
              child: const Text('Change connection'),
            ),
          ),
        ],
      );
    }

    final children = <Widget>[];

    // Update banner (shown when the startup/manual check found a newer release)
    final update = _updates.available;
    final appVer = _updates.currentVersion.isNotEmpty ? _updates.currentVersion : _appVersion;
    if (update != null && _dismissedUpdateVersion != update.version) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 2, 6),
          decoration: BoxDecoration(
            color: BColor.accentSoft.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BColor.accent.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: [
              Icon(Icons.system_update_rounded, size: 18, color: BColor.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Update available: v${update.version}'
                  '${appVer.isNotEmpty ? ' (you have $appVer)' : ''}',
                  style: TextStyle(fontSize: 13, color: BColor.text),
                ),
              ),
              TextButton(
                onPressed: _openUpdateFlow,
                style: TextButton.styleFrom(
                  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                child: const Text('Update'),
              ),
              IconButton(
                tooltip: tr(context, 'Dismiss'),
                icon: Icon(Icons.close_rounded, size: 18, color: BColor.dim),
                onPressed: () => setState(() => _dismissedUpdateVersion = update.version),
              ),
            ],
          ),
        ),
      ));
    }

    // New Chat (same action as the sidebar button in Bionic)
    if (_canSend) {
      children.add(Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      child: Material(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _creatingChat ? null : _newChat,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                if (_creatingChat)
                  const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Icon(Icons.add_rounded, size: 19, color: BColor.dim),
                const SizedBox(width: 8),
                Text('New Chat', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: BColor.text)),
                const Spacer(),
                Icon(Icons.chevron_right_rounded, size: 18, color: BColor.muted),
              ],
            ),
          ),
        ),
      ),
      ));
    }

    // Projects section
    final canCreateProject = _canCreateProjects;
    children.add(_SectionHeader(
      'Projects',
      action: canCreateProject
          ? IconButton(
              key: const ValueKey('new-project-button'),
              tooltip: tr(context, 'New project'),
              icon: Icon(Icons.create_new_folder_outlined, size: 19, color: BColor.dim),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 26),
              visualDensity: VisualDensity.compact,
              onPressed: () => _createProject(),
            )
          : null,
    ));
    if (named.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('No projects yet', style: TextStyle(fontSize: 13, color: BColor.muted)),
            if (canCreateProject)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextButton.icon(
                  key: const ValueKey('new-project-empty-button'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _createProject(),
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: const Text('New project'),
                ),
              ),
          ],
        ),
      ));
    }
    for (final p in named) {
      final payload = _payloads[p.id];
      final expanded = _expanded.contains(p.id);
      final mainSessions = (payload?.sessions ?? const <SessionMeta>[]).where((s) => !s.isTransient).toList();
      final transientSessions = (payload?.sessions ?? const <SessionMeta>[]).where((s) => s.isTransient).toList();
      children.add(InkWell(
        onTap: () => setState(() => expanded ? _expanded.remove(p.id) : _expanded.add(p.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: Row(
            children: [
              Icon(
                expanded ? Icons.folder_open_outlined : Icons.folder_outlined,
                size: 18,
                color: BColor.dim,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: BColor.text),
                ),
              ),
              if (mainSessions.any((s) => s.isAwaitingApproval || s.id == _pendingSessionId))
                Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: _Dot(color: BColor.amber),
                ),
              if (mainSessions.any((s) => s.isWorking) && !mainSessions.any((s) => s.isAwaitingApproval || s.id == _pendingSessionId))
                Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: _Dot(color: BColor.accent),
                ),
              Text('${payload?.mainCount ?? p.sessionCount}', style: TextStyle(fontSize: 12, color: BColor.muted)),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: expanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 140),
                child: Icon(Icons.chevron_right_rounded, size: 18, color: BColor.muted),
              ),
            ],
          ),
        ),
      ));
      if (expanded) {
        for (final s in mainSessions) {
          children.add(_SessionRow(
            session: s,
            unread: _isUnread(s),
            awaiting: s.id == _pendingSessionId,
            onTap: () => _openSession(p.id, p.name, s),
          ));
        }
        if (transientSessions.isNotEmpty) {
          final show = _showSub.contains(p.id);
          children.add(InkWell(
            onTap: () => setState(() => show ? _showSub.remove(p.id) : _showSub.add(p.id)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(40, 8, 14, 8),
              child: Row(
                children: [
                  Icon(Icons.account_tree_outlined, size: 14, color: BColor.muted),
                  const SizedBox(width: 8),
                  Text(
                    show ? 'Hide sub-sessions' : 'Sub-sessions (${transientSessions.length})',
                    style: TextStyle(fontSize: 12.5, color: BColor.muted),
                  ),
                ],
              ),
            ),
          ));
          if (show) {
            for (final s in transientSessions) {
              children.add(_SessionRow(
                session: s,
                unread: _isUnread(s),
                awaiting: s.id == _pendingSessionId,
                transient: true,
                onTap: () => _openSession(p.id, p.name, s),
              ));
            }
          }
        }
      }
    }

    // Chats section ("No Project" sessions, like the desktop sidebar)
    children.add(_SectionHeader('Chats', trailing: chats.isEmpty ? null : '${chats.length}'));
    if (chats.isEmpty) {
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text('No chats yet', style: TextStyle(fontSize: 13, color: BColor.muted)),
      ));
    }
    for (final c in chats) {
      final s = c.session;
      children.add(Dismissible(
        key: ValueKey('chat-swipe-${c.projectId}-${s.id}'),
        direction: DismissDirection.horizontal,
        dismissThresholds: const {DismissDirection.startToEnd: 0.25, DismissDirection.endToStart: 0.25},
        background: _SwipeBg(
          alignment: Alignment.centerLeft,
          icon: c.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
          label: c.pinned ? 'Unpin' : 'Pin',
          color: BColor.accent,
        ),
        secondaryBackground: _SwipeBg(
          alignment: Alignment.centerRight,
          icon: Icons.more_horiz_rounded,
          label: 'Rename · Move · Remove',
          color: BColor.amber,
        ),
        confirmDismiss: (dir) async {
          if (dir == DismissDirection.startToEnd) {
            await ChatPrefsStore.setPinned(widget.prefs, c.projectId, s.id, !c.pinned);
            if (mounted) setState(() {});
          } else {
            await _chatActions(c);
          }
          return false;
        },
        child: _ChatRow(
          session: s,
          title: c.title,
          pinned: c.pinned,
          unread: _isUnread(s),
          awaiting: s.id == _pendingSessionId,
          onTap: () => _openSession(c.projectId, c.projectName, s),
        ),
      ));
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 30),
      children: children,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.trailing, this.action});

  final String title;
  final String? trailing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: BColor.muted,
              ),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: TextStyle(fontSize: 11, color: BColor.muted)),
          ?action,
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 7});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.session,
    required this.unread,
    required this.onTap,
    this.awaiting = false,
    this.transient = false,
  });

  final SessionMeta session;
  final bool unread;
  final VoidCallback onTap;
  final bool awaiting;
  final bool transient;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(transient ? 56 : 38, 9, 14, 9),
        child: Row(
          children: [
            _statusIndicator(session),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                session.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: transient ? 13.5 : 14.5,
                  height: 1.2,
                  fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                  color: transient
                      ? BColor.muted
                      : (unread || session.isWorking ? BColor.text : BColor.dim),
                ),
              ),
            ),
            if (unread) ...[
              const SizedBox(width: 8),
              _Dot(color: BColor.accent, size: 6),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusIndicator(SessionMeta s) {
    if (s.isAwaitingApproval || awaiting) return _Dot(color: BColor.amber);
    if (s.isWorking) return _Dot(color: BColor.accent);
    return const SizedBox(width: 7, height: 7);
  }
}

/// A chat as shown in the list: the session plus the local title / pin state.
class _ChatView {
  const _ChatView({
    required this.projectId,
    required this.projectName,
    required this.session,
    required this.title,
    required this.pinned,
  });

  final String projectId;
  final String projectName;
  final SessionMeta session;
  final String title;
  final bool pinned;
}

/// Creates a project on the PC: name + optional working directory.
class _NewProjectDialog extends StatefulWidget {
  const _NewProjectDialog({required this.client});

  final ApiClient client;

  @override
  State<_NewProjectDialog> createState() => _NewProjectDialogState();
}

class _NewProjectDialogState extends State<_NewProjectDialog> {
  final _name = TextEditingController();
  final _wd = TextEditingController();
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _wd.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a project name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    ControlResult r;
    try {
      r = await widget.client.createProject(name: name, workingDirectory: _wd.text);
    } catch (e) {
      r = ControlResult(ok: false, error: '$e');
    }
    if (!mounted) return;
    if (r.ok && r.project != null) {
      Navigator.of(context).pop(r.project);
      return;
    }
    setState(() {
      _busy = false;
      _error = r.error == 'create_project_failed' && r.detail.isNotEmpty
          ? r.detail
          : controlErrorText(r.error, fallback: 'Could not create the project.');
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BColor.panel,
      title: const Text('New project', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('new-project-name'),
              controller: _name,
              autofocus: true,
              enabled: !_busy,
              maxLength: 120,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: tr(context, 'Project name'), counterText: ''),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('new-project-dir'),
              controller: _wd,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: tr(context, 'Working directory'),
                helperText: tr(context, 'Optional. Leave empty to let the harness create the folder'),
                helperMaxLines: 2,
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(_error, style: TextStyle(fontSize: 12.5, color: BColor.red)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          key: const ValueKey('new-project-create'),
          style: FilledButton.styleFrom(minimumSize: const Size(92, 42)),
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Create'),
        ),
      ],
    );
  }
}

/// Coloured background revealed when a chat row is swiped.
class _SwipeBg extends StatelessWidget {
  const _SwipeBg({required this.alignment, required this.icon, required this.label, required this.color});

  final Alignment alignment;
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final left = alignment == Alignment.centerLeft;
    return Container(
      color: color.withValues(alpha: 0.16),
      padding: EdgeInsets.only(left: left ? 18 : 0, right: left ? 0 : 18),
      alignment: alignment,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!left) ...[Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)), const SizedBox(width: 8)],
          Icon(icon, size: 18, color: color),
          if (left) ...[const SizedBox(width: 8), Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color))],
        ],
      ),
    );
  }
}

/// Target chosen in the "Share to PocketHarness" sheet.
class _ShareTarget {
  const _ShareTarget({required this.projectId, required this.sessionId, required this.title, this.newChat = false});

  final String projectId;
  final String sessionId;
  final String title;
  final bool newChat;
}

class _ShareTargetSheet extends StatelessWidget {
  const _ShareTargetSheet({required this.chats});

  final List<_ChatView> chats;

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.7;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
              child: Text('Send to…', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
            ),
            ListTile(
              key: const ValueKey('share-new-chat'),
              leading: Icon(Icons.add_comment_outlined, size: 20, color: BColor.accent),
              title: Text('New chat', style: TextStyle(fontSize: 14.5, color: BColor.text)),
              onTap: () => Navigator.of(context).pop(const _ShareTarget(projectId: '', sessionId: '', title: 'New chat', newChat: true)),
            ),
            Divider(height: 1, color: BColor.border),
            Flexible(
              child: chats.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text('No chats loaded yet', style: TextStyle(fontSize: 13, color: BColor.dim)),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: chats.length,
                      separatorBuilder: (_, _) => Divider(height: 1, color: BColor.border),
                      itemBuilder: (context, i) {
                        final c = chats[i];
                        return ListTile(
                          dense: true,
                          leading: Icon(c.pinned ? Icons.push_pin_rounded : Icons.chat_bubble_outline_rounded, size: 18, color: BColor.dim),
                          title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: BColor.text)),
                          subtitle: Text(
                            [if (c.projectName.isNotEmpty && c.projectName != kNoProject) c.projectName, if (c.session.updatedAt > 0) formatAgo(c.session.updatedAt)].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: BColor.dim),
                          ),
                          onTap: () => Navigator.of(context).pop(_ShareTarget(projectId: c.projectId, sessionId: c.session.id, title: c.title)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.session,
    required this.unread,
    required this.onTap,
    this.title,
    this.pinned = false,
    this.awaiting = false,
  });

  final SessionMeta session;
  final String? title;
  final bool pinned;
  final bool unread;
  final bool awaiting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[
      if ((session.modelDisplay ?? '').isNotEmpty) session.modelDisplay!,
      if (session.updatedAt > 0) formatAgo(session.updatedAt),
    ];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 9, 14, 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: session.isAwaitingApproval || awaiting
                  ? _Dot(color: BColor.amber)
                  : session.isWorking
                      ? _Dot(color: BColor.accent)
                      : const SizedBox(width: 7, height: 7),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (pinned) ...[
                        Icon(Icons.push_pin_rounded, size: 13, color: BColor.accent),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          title ?? session.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.25,
                            fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                            color: unread || session.isWorking ? BColor.text : BColor.dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (subtitleParts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitleParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: BColor.muted),
                      ),
                    ),
                ],
              ),
            ),
            if (unread) ...[
              Padding(
                padding: EdgeInsets.only(top: 5),
                child: _Dot(color: BColor.accent, size: 6),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
