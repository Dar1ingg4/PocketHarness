import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../control_text.dart';
import '../models.dart';
import '../saved_hosts.dart';
import '../theme.dart';
import 'connect_screen.dart';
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

  @override
  void initState() {
    super.initState();
    _loadViewed();
    _load();
    _pollControl();
    _controlTimer = Timer.periodic(const Duration(seconds: 5), (_) => _pollControl());
  }

  @override
  void dispose() {
    _controlTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollControl() async {
    if (_controlPolling || !mounted) return;
    _controlPolling = true;
    try {
      final st = await widget.client.controlStatus();
      if (!mounted) return;
      final pendingId = (st.available && st.active && st.pending != null) ? st.composer?.sessionId : null;
      if (pendingId != _pendingSessionId) setState(() => _pendingSessionId = pendingId);
    } catch (_) {
      // The list still works without remote control.
    } finally {
      _controlPolling = false;
    }
  }

  bool get _canSend => widget.client.can('send') && widget.client.harnessCan('send') && !_accessRevoked;

  bool get _accessRevoked => _error != null && _projects.isEmpty && _error!.startsWith('Access denied');

  void _goToConnect({String? url}) {
    final saved = ConnectionStore.load(widget.prefs);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ConnectScreen(
          prefs: widget.prefs,
          initialUrl: url ?? saved?.baseUrl ?? widget.client.baseUrl,
          initialToken: saved?.isMaster == true ? saved?.token : '',
        ),
      ),
    );
  }

  Future<void> _disconnect() async {
    await ConnectionStore.clear(widget.prefs);
    if (!mounted) return;
    _goToConnect();
  }

  String get _deviceSummary {
    if (widget.client.isMaster) return 'PC admin (master token)';
    return widget.prefs.getString('device_name') ?? 'Paired device';
  }

  String get _accessSummary {
    if (widget.client.isMaster) return 'Master token · full access';
    final s = widget.client.scopes;
    final parts = <String>[
      if (s.contains('view')) 'View',
      if (s.contains('send')) 'Control',
      if (s.contains('models')) 'Model',
      if (s.contains('admin')) 'Admin',
    ];
    return parts.isEmpty ? 'No permissions' : parts.join(' · ');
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
            projectId: pid,
            projectName: pname,
            sessionId: r.sessionId,
            initialTitle: 'New chat',
          ),
        ),
      );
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
      final revoked = e is ApiException && e.statusCode == 401;
      if (silent && _projects.isNotEmpty && !revoked) {
        setState(() => _refreshing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      } else {
        setState(() {
          _loading = false;
          _refreshing = false;
          _error = e.toString();
          if (revoked) {
            // The device was disconnected on the PC: drop the stale list and
            // show the error view with a way to request access again.
            _projects = [];
            _payloads = {};
            _pendingSessionId = null;
          }
        });
      }
    }
  }

  Future<void> _openSession(String projectId, String projectName, SessionMeta s) async {
    await _markViewed(s);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionScreen(
          client: widget.client,
          projectId: projectId,
          projectName: projectName,
          sessionId: s.id,
          initialTitle: s.title,
        ),
      ),
    );
    if (mounted) _load(silent: true);
  }

  Future<void> _openSettings() async {
    final saved = ConnectionStore.load(widget.prefs);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Connection', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              _InfoRow(label: 'Bridge', value: widget.client.baseUrl),
              _InfoRow(label: 'PC', value: widget.hostname ?? '—'),
              _InfoRow(label: 'Device', value: _deviceSummary),
              _InfoRow(label: 'Access', value: _accessSummary),
              const SizedBox(height: 16),
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: BColor.panelHi,
                  foregroundColor: BColor.text,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  _load(silent: true);
                },
                child: const Text('Reconnect'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => ConnectScreen(
                        prefs: widget.prefs,
                        initialUrl: saved?.baseUrl ?? widget.client.baseUrl,
                        initialToken: saved?.token ?? widget.client.token,
                      ),
                    ),
                  );
                },
                child: const Text('Change connection'),
              ),
            ],
          ),
        ),
      ),
    );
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
      drawer: _buildMenuDrawer(context),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: BColor.accent, borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.auto_awesome_rounded, size: 16, color: Colors.white),
            ),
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
              tooltip: 'New chat',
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
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () => _load(silent: _projects.isNotEmpty),
            ),
          IconButton(
            tooltip: 'Connection',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: BColor.accent,
        backgroundColor: BColor.panel,
        onRefresh: () => _load(silent: _projects.isNotEmpty),
        child: _buildBody(named, chats),
      ),
    );
  }

  void _closeMenu() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) _scaffoldKey.currentState!.closeDrawer();
  }

  Widget _buildMenuDrawer(BuildContext context) {
    final hosts = HostStore.load(widget.prefs);
    final harness = widget.client.harnessName.isNotEmpty
        ? widget.client.harnessName
        : (widget.client.harnessId.isNotEmpty ? widget.client.harnessId : 'harness');
    return Drawer(
      backgroundColor: BColor.panel,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: BColor.accent, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.auto_awesome_rounded, size: 19, color: Colors.white),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('PocketHarness', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: BColor.text)),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.hostname ?? 'PC'} · $harness',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: BColor.dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: BColor.border),
            ListTile(
              dense: true,
              leading: const Icon(Icons.settings_outlined, size: 20, color: BColor.dim),
              title: const Text('Connection & access', style: TextStyle(fontSize: 14, color: BColor.text)),
              subtitle: Text(
                '$_deviceSummary · $_accessSummary',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: BColor.dim),
              ),
              onTap: () {
                _closeMenu();
                _openSettings();
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.dns_outlined, size: 20, color: BColor.dim),
              title: const Text('Change host / add host', style: TextStyle(fontSize: 14, color: BColor.text)),
              subtitle: Text(
                prettyBridgeAddress(widget.client.baseUrl),
                style: const TextStyle(fontSize: 11.5, color: BColor.dim, fontFamily: 'monospace'),
              ),
              onTap: () {
                _closeMenu();
                _goToConnect();
              },
            ),
            const Divider(height: 1, color: BColor.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 2),
              child: Row(
                children: [
                  const Text(
                    'QUICK CONNECT',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BColor.muted, letterSpacing: 0.6),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () {
                      _closeMenu();
                      _goToConnect();
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add host'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: hosts.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Text(
                        'Saved hosts appear here for one-tap switching. Open the connect screen to add one.',
                        style: TextStyle(fontSize: 12.5, height: 1.45, color: BColor.dim),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      children: [
                        for (final h in hosts)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              h.baseUrl == widget.client.baseUrl ? Icons.check_circle_rounded : Icons.dns_outlined,
                              size: 20,
                              color: h.baseUrl == widget.client.baseUrl ? BColor.green : BColor.dim,
                            ),
                            title: Text(h.label, style: const TextStyle(fontSize: 14, color: BColor.text)),
                            subtitle: Text(
                              h.address,
                              style: const TextStyle(fontSize: 11.5, color: BColor.dim, fontFamily: 'monospace'),
                            ),
                            onTap: () {
                              _closeMenu();
                              if (h.baseUrl != widget.client.baseUrl) _goToConnect(url: h.address);
                            },
                          ),
                      ],
                    ),
            ),
            const Divider(height: 1, color: BColor.border),
            ListTile(
              leading: const Icon(Icons.logout_rounded, size: 20, color: BColor.red),
              title: const Text('Disconnect', style: TextStyle(fontSize: 14, color: BColor.red)),
              onTap: () {
                _closeMenu();
                _disconnect();
              },
            ),
          ],
        ),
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
            _accessRevoked ? 'Access revoked' : 'Cannot reach the bridge',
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
              style: FilledButton.styleFrom(minimumSize: const Size(160, 44)),
              onPressed: _load,
              child: const Text('Retry'),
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(label, style: const TextStyle(fontSize: 13, color: BColor.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, color: BColor.text),
            ),
          ),
        ],
      ),
    );
  }
}
