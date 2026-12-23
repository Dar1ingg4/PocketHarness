import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_settings.dart';
import '../control_text.dart';
import '../events.dart';
import '../models.dart';
import '../notification_center.dart';
import '../reconnect_flow.dart';
import '../theme.dart';
import '../update_center.dart';
import '../updater.dart';
import '../widgets/brand_logo.dart';
import '../widgets/limits_sheet.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/update_dialog.dart';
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
  // signed-in session: Home owns the center, SessionScreen shares its client.
  NotificationCenter? _notifCenter;
  StreamSubscription<SessionRef>? _notifOpenSub;

  // "Disconnected on the PC" after Stop in the overlay: no traffic to the PC
  // until the user taps Reconnect (unless auto-reconnect is enabled in settings).
  bool _revoked = false;
  bool _reconnecting = false;
  bool _reconnectInFlight = false;
  bool _loadInFlight = false;
  Timer? _autoReconnectTimer;
  DateTime? _autoReconnectUntil;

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
  }

  void _startNotifications() {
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
    _notifOpenSub?.cancel();
    _notifOpenSub = null;
    _notifCenter?.dispose();
    _notifCenter = null;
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

  Future<void> _newChat() async {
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
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SessionScreen(
            client: widget.client,
            prefs: widget.prefs,
            projectId: pid,
            projectName: pname,
            sessionId: r.sessionId,
            initialTitle: 'New chat',
          ),
        ),
      );
      if (mounted) widget.client.events.focus(null, null);
    } else {
      await _openSession(pid, pname, found);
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
        });
      } catch (e) {
        if (!mounted) return;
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

  Future<void> _openSession(String projectId, String projectName, SessionMeta s) async {
    await _markViewed(s);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionScreen(
          client: widget.client,
          prefs: widget.prefs,
          projectId: projectId,
          projectName: projectName,
          sessionId: s.id,
          initialTitle: s.title,
        ),
      ),
    );
    if (!mounted) return;
    widget.client.events.focus(null, null);
    _load(silent: true);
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
    final chats = <SessionMeta>[];
    for (final p in _projects.where((p) => p.name == kNoProject)) {
      final payload = _payloads[p.id];
      if (payload == null) continue;
      chats.addAll(payload.sessions.where((s) => !s.isTransient));
    }
    chats.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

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
        appVersion: _appVersion,
      ),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
      appBar: AppBar(
        toolbarHeight: 60,
        leading: IconButton(
          tooltip: tr(context, 'Menu'),
          icon: const Icon(Icons.menu_rounded, color: BColor.dim),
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
                  const Text('PocketHarness', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: BColor.text)),
                  const SizedBox(height: 1),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(color: BColor.green, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: BColor.dim),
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
      body: RefreshIndicator(
        color: BColor.accent,
        backgroundColor: BColor.panel,
        onRefresh: () => _accessRevoked ? _reconnect() : _load(silent: _projects.isNotEmpty),
        child: _buildBody(named, chats),
      ),
    );
  }

  Widget _buildBody(List<ProjectInfo> named, List<SessionMeta> chats) {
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
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: BColor.dim),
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
              const Icon(Icons.system_update_rounded, size: 18, color: BColor.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Update available: v${update.version}'
                  '${appVer.isNotEmpty ? ' (you have $appVer)' : ''}',
                  style: const TextStyle(fontSize: 13, color: BColor.text),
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
                icon: const Icon(Icons.close_rounded, size: 18, color: BColor.dim),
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
                  const Icon(Icons.add_rounded, size: 19, color: BColor.dim),
                const SizedBox(width: 8),
                const Text('New Chat', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: BColor.text)),
                const Spacer(),
                const Icon(Icons.chevron_right_rounded, size: 18, color: BColor.muted),
              ],
            ),
          ),
        ),
      ),
      ));
    }

    // Projects section
    children.add(const _SectionHeader('Projects'));
    if (named.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text('No projects yet', style: TextStyle(fontSize: 13, color: BColor.muted)),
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
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: BColor.text),
                ),
              ),
              if (mainSessions.any((s) => s.isAwaitingApproval || s.id == _pendingSessionId))
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: _Dot(color: BColor.amber),
                ),
              if (mainSessions.any((s) => s.isWorking) && !mainSessions.any((s) => s.isAwaitingApproval || s.id == _pendingSessionId))
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: _Dot(color: BColor.accent),
                ),
              Text('${payload?.mainCount ?? p.sessionCount}', style: const TextStyle(fontSize: 12, color: BColor.muted)),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: expanded ? 0.25 : 0,
                duration: const Duration(milliseconds: 140),
                child: const Icon(Icons.chevron_right_rounded, size: 18, color: BColor.muted),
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
                  const Icon(Icons.account_tree_outlined, size: 14, color: BColor.muted),
                  const SizedBox(width: 8),
                  Text(
                    show ? 'Hide sub-sessions' : 'Sub-sessions (${transientSessions.length})',
                    style: const TextStyle(fontSize: 12.5, color: BColor.muted),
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
      children.add(const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text('No chats yet', style: TextStyle(fontSize: 13, color: BColor.muted)),
      ));
    }
    final noProject = _projects.where((p) => p.name == kNoProject).toList();
    final noProjectId = noProject.isEmpty ? '' : noProject.first.id;
    for (final s in chats) {
      children.add(_ChatRow(
        session: s,
        unread: _isUnread(s),
        awaiting: s.id == _pendingSessionId,
        onTap: () => _openSession(noProjectId, kNoProject, s),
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
  const _SectionHeader(this.title, {this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: BColor.muted,
              ),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: const TextStyle(fontSize: 11, color: BColor.muted)),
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
              const _Dot(color: BColor.accent, size: 6),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusIndicator(SessionMeta s) {
    if (s.isAwaitingApproval || awaiting) return const _Dot(color: BColor.amber);
    if (s.isWorking) return const _Dot(color: BColor.accent);
    return const SizedBox(width: 7, height: 7);
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({required this.session, required this.unread, required this.onTap, this.awaiting = false});

  final SessionMeta session;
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
                  ? const _Dot(color: BColor.amber)
                  : session.isWorking
                      ? const _Dot(color: BColor.accent)
                      : const SizedBox(width: 7, height: 7),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.25,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                      color: unread || session.isWorking ? BColor.text : BColor.dim,
                    ),
                  ),
                  if (subtitleParts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitleParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: BColor.muted),
                      ),
                    ),
                ],
              ),
            ),
            if (unread) ...[
              const Padding(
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
