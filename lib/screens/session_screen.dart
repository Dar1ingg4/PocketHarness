import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../control_text.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/block_view.dart';
import '../widgets/composer.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/model_sheet.dart';

class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.client,
    required this.prefs,
    required this.projectId,
    required this.projectName,
    required this.sessionId,
    this.initialTitle,
  });

  final ApiClient client;
  final SharedPreferences prefs;
  final String projectId;
  final String projectName;
  final String sessionId;
  final String? initialTitle;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  static const int _pageSize = 60;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scroll = ScrollController();
  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();

  final List<Map<String, dynamic>> _blocks = [];
  SessionMeta? _meta;
  String? _head;
  String? _nextOlder;
  int? _totalEntries;
  bool _loading = true;
  bool _loadingOlder = false;
  bool _polling = false;
  String? _error;
  Timer? _timer;

  // Remote control state (CDP bridge)
  ControlStatus? _control;
  bool _controlPolling = false;
  bool _accessLost = false; // the PC revoked this device (e.g. Stop in the overlay)
  bool _controlBusy = false; // sending / stopping
  bool _approvalBusy = false;
  bool _hasText = false;
  ModelsResult? _modelsCache;
  bool _stickToBottom = false;
  bool _wasAtBottomOnFocus = false;

  @override
  void initState() {
    super.initState();
    _load();
    _pollControl();
    _composerFocus.addListener(_onFocusChanged);
    _timer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      _poll();
      _pollControl();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    _composer.dispose();
    _composerFocus.removeListener(_onFocusChanged);
    _composerFocus.dispose();
    super.dispose();
  }

  // The soft keyboard resizes the transcript area; keep the newest messages
  // in view when the user was already reading at the bottom.
  void _onFocusChanged() {
    if (_composerFocus.hasFocus) {
      _wasAtBottomOnFocus = _nearBottom;
      if (_wasAtBottomOnFocus) {
        _scrollToBottomSoon();
        Future<void>.delayed(const Duration(milliseconds: 380), () {
          if (mounted && _composerFocus.hasFocus && _wasAtBottomOnFocus) _scrollToBottomSoon();
        });
      }
    } else if (_wasAtBottomOnFocus) {
      _wasAtBottomOnFocus = false;
      Future<void>.delayed(const Duration(milliseconds: 380), () {
        if (mounted) _scrollToBottomSoon();
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Transcript loading / polling (read-only bridge API)
  // ---------------------------------------------------------------------------

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.client.blocks(
        widget.projectId,
        widget.sessionId,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _blocks
          ..clear()
          ..addAll(page.blocks);
        _meta = page.session;
        _head = page.headEntryId;
        _nextOlder = page.nextOlder;
        _totalEntries = page.totalEntries;
        _loading = false;
      });
      _scrollToBottomSoon();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _scrollToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  bool get _nearBottom {
    if (!_scroll.hasClients) return true;
    final p = _scroll.position;
    return p.maxScrollExtent - p.pixels < 90;
  }

  bool _metaDiffers(SessionMeta s) {
    final m = _meta;
    if (m == null) return true;
    return s.status != m.status ||
        s.contextTokens != m.contextTokens ||
        s.title != m.title ||
        s.queuedCount != m.queuedCount ||
        s.model != m.model ||
        s.modelDisplay != m.modelDisplay ||
        s.reasoning != m.reasoning;
  }

  Future<void> _poll() async {
    // _head can be null for an empty chat (new chat in a non-Bionic adapter);
    // still poll so the first message shows up without leaving the screen.
    if (_polling || _loading || _loadingOlder || !mounted) return;
    _polling = true;
    try {
      final page = await widget.client.blocks(
        widget.projectId,
        widget.sessionId,
        head: _head,
        limit: _pageSize,
      );
      if (!mounted) return;
      if (!page.unchanged) {
        final wasBottom = _nearBottom || _stickToBottom;
        _stickToBottom = false;
        // Merge the fresh newest page with any older pages the user already
        // loaded: everything before the first overlapping block is older.
        final freshIds = <String>{
          for (final b in page.blocks)
            if (b['id'] is String) b['id'] as String,
        };
        var cut = _blocks.length;
        for (var i = 0; i < _blocks.length; i++) {
          final id = _blocks[i]['id'];
          if (id is String && freshIds.contains(id)) {
            cut = i;
            break;
          }
        }
        final keptOld = _blocks.sublist(0, cut);
        final hasOlderLoaded = keptOld.isNotEmpty;
        setState(() {
          _blocks
            ..clear()
            ..addAll(keptOld)
            ..addAll(page.blocks);
          _meta = page.session ?? _meta;
          _head = page.headEntryId;
          if (!hasOlderLoaded) _nextOlder = page.nextOlder;
          _totalEntries = page.totalEntries;
        });
        if (wasBottom) _scrollToBottomSoon();
      } else if (page.session != null) {
        if (_metaDiffers(page.session!)) {
          setState(() => _meta = page.session);
        }
      }
    } catch (_) {
      // Keep the last good state; the next tick will retry.
    } finally {
      _polling = false;
    }
  }

  Future<void> _loadOlder() async {
    final before = _nextOlder;
    if (before == null || _loadingOlder) return;
    setState(() => _loadingOlder = true);
    final oldMax = _scroll.hasClients ? _scroll.position.maxScrollExtent : 0.0;
    try {
      final page = await widget.client.blocks(
        widget.projectId,
        widget.sessionId,
        before: before,
        limit: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _blocks.insertAll(0, page.blocks);
        _nextOlder = page.nextOlder;
        _loadingOlder = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final delta = _scroll.position.maxScrollExtent - oldMax;
        if (delta > 0) {
          _scroll.jumpTo(_scroll.position.pixels + delta);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingOlder = false);
      _toast('Could not load older messages: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Remote control polling + actions (CDP bridge)
  // ---------------------------------------------------------------------------

  Future<void> _pollControl() async {
    if (_controlPolling || !mounted) return;
    _controlPolling = true;
    try {
      final st = await widget.client.controlStatus();
      if (!mounted) return;
      final prev = _control;
      final changed = prev == null ||
          prev.available != st.available ||
          prev.active != st.active ||
          prev.composer?.sessionId != st.composer?.sessionId ||
          prev.composer?.primaryLabel != st.composer?.primaryLabel ||
          prev.composer?.model != st.composer?.model ||
          prev.composer?.reasoning != st.composer?.reasoning ||
          prev.pending?.signature != st.pending?.signature ||
          prev.activeTitle != st.activeTitle;
      if (changed) setState(() => _control = st);
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 401) {
        if (!_accessLost) setState(() { _accessLost = true; _control ??= ControlStatus.offline; });
      } else if (_control == null) {
        setState(() => _control = ControlStatus.offline);
      }
    } finally {
      _controlPolling = false;
    }
  }

  bool get _controlAvailable => _control == null || _control!.available;

  bool get _canSend => !_accessLost && widget.client.can('send') && widget.client.harnessCan('send');
  bool get _canModels => !_accessLost && widget.client.can('models') && widget.client.harnessCan('models');

  bool get _activeInHarness =>
      _control != null && _control!.available && _control!.composer?.sessionId == widget.sessionId;

  bool get _working {
    if (_activeInHarness) return _control!.composer!.primaryLabel == 'Interrupt';
    return _meta?.isWorking ?? false;
  }

  PendingApproval? get _pendingHere {
    final c = _control;
    if (c == null || !c.available || !c.active || c.pending == null) return null;
    if (c.composer?.sessionId != widget.sessionId) return null;
    return c.pending;
  }

  bool get _pendingElsewhere {
    final c = _control;
    if (c == null || !c.available || !c.active || c.pending == null) return false;
    return c.composer?.sessionId != widget.sessionId;
  }

  String get _chipModel {
    final c = _control?.composer;
    if (_activeInHarness && c != null && c.model.isNotEmpty) return c.model;
    return prettyModelName(_meta?.modelDisplay);
  }

  String get _chipReasoning {
    final c = _control?.composer;
    if (_activeInHarness && c != null && c.reasoning.isNotEmpty) return c.reasoning;
    return reasoningDisplayLabel(_meta?.reasoning);
  }

  void _toast(String text) {
    if (!mounted) return;
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    if (!_canSend) {
      _toast('This device is not allowed to send tasks');
      return;
    }
    final text = _composer.text.trim();
    if (text.isEmpty || _controlBusy) return;
    setState(() => _controlBusy = true);
    final r = await widget.client.controlPost('prompt', {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'text': text,
    });
    if (!mounted) return;
    if (r.ok) {
      _composer.clear();
      _stickToBottom = true;
      setState(() {
        _hasText = false;
        _controlBusy = false;
      });
      if (r.queued) _toast('Added to send queue');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _poll();
      _pollControl();
      await Future<void>.delayed(const Duration(milliseconds: 900));
      _poll();
    } else {
      setState(() => _controlBusy = false);
      _toast(controlErrorText(r.error, fallback: 'Could not send the message'));
      _pollControl();
    }
  }

  Future<void> _interrupt() async {
    if (_controlBusy || !_canSend) return;
    setState(() => _controlBusy = true);
    final r = await widget.client.controlPost('interrupt', {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
    });
    if (!mounted) return;
    setState(() => _controlBusy = false);
    if (!r.ok) {
      _toast(controlErrorText(r.error, fallback: 'Could not stop the session'));
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _poll();
    _pollControl();
  }

  Future<void> _answer(String label, {String? freeForm}) async {
    if (_approvalBusy || !_canSend) return;
    setState(() => _approvalBusy = true);
    final body = <String, dynamic>{
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'label': label,
    };
    if (freeForm != null && freeForm.isNotEmpty) body['freeForm'] = freeForm;
    final r = await widget.client.controlPost('answer', body);
    if (!mounted) return;
    setState(() => _approvalBusy = false);
    if (r.ok) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      _poll();
      _pollControl();
    } else if (r.freeFormRequired) {
      final text = await _askFreeForm();
      if (text != null && text.isNotEmpty) {
        await _answer(label, freeForm: text);
      } else {
        _pollControl();
      }
    } else {
      _toast(controlErrorText(r.error, fallback: 'Could not submit the answer'));
      _pollControl();
    }
  }

  Future<String?> _askFreeForm() async {
    final ctrl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BColor.panel,
        title: const Text('Your answer', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'Tell the agent what to do instead…'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 42)),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return res;
  }

  Future<void> _openModelSheet() async {
    if (!_canModels) {
      _toast('This device is not allowed to change the model');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => ModelSheet(
        client: widget.client,
        projectId: widget.projectId,
        sessionId: widget.sessionId,
        currentModel: _chipModel,
        currentReasoning: _chipReasoning,
        initial: _modelsCache,
        onLoaded: (r) => _modelsCache = r,
        onChanged: () {
          _poll();
          _pollControl();
        },
      ),
    );
    if (mounted) {
      _poll();
      _pollControl();
    }
  }

  void _openSubSession(String sessionId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionScreen(
          client: widget.client,
          prefs: widget.prefs,
          projectId: widget.projectId,
          projectName: widget.projectName,
          sessionId: sessionId,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Navigation drawer (same menu as on the Home screen)
  // ---------------------------------------------------------------------------

  void _closeMenu() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) _scaffoldKey.currentState!.closeDrawer();
  }

  void _goToConnect({String? url}) {
    openConnectScreen(context, widget.prefs, widget.client, url: url);
  }

  Future<void> _disconnect() async {
    await ConnectionStore.clear(widget.prefs);
    if (!mounted) return;
    _goToConnect();
  }

  void _openConnectionInfo() {
    showConnectionSheet(
      context,
      client: widget.client,
      prefs: widget.prefs,
      hostname: ConnectionStore.load(widget.prefs)?.hostname,
      onReconnect: _load,
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final meta = _meta;
    final title = meta?.title ?? widget.initialTitle ?? 'Session';
    final subtitleParts = <String>[
      widget.projectName,
      if (_chipModel.isNotEmpty) _chipModel,
      if (_chipReasoning.isNotEmpty) _chipReasoning,
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: AppMenuDrawer(
        client: widget.client,
        prefs: widget.prefs,
        hostname: ConnectionStore.load(widget.prefs)?.hostname,
        onClose: _closeMenu,
        onConnectionInfo: _openConnectionInfo,
        onGoToConnect: _goToConnect,
        onDisconnect: _disconnect,
      ),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
      appBar: AppBar(
        toolbarHeight: 60,
        leadingWidth: 96,
        leading: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded, color: BColor.dim),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            IconButton(
              tooltip: 'Menu',
              icon: const Icon(Icons.menu_rounded, color: BColor.dim),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
          ],
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                if (meta != null) _SessionStatusDot(meta, pending: _pendingHere != null || _pendingElsewhere),
                if (meta != null) const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: BColor.dim),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          if (meta?.isAwaitingApproval == true) const _ApprovalBanner(),
          Expanded(child: _buildBody()),
          if (_pendingElsewhere)
            _NoticeBar(
              icon: Icons.hourglass_top_rounded,
              color: BColor.amber,
              text: _control!.activeTitle.isNotEmpty
                  ? 'Approval needed in another chat: ${_control!.activeTitle}'
                  : 'Approval needed in another chat',
            ),
          if (!_controlAvailable)
            _NoticeBar(
              icon: Icons.info_outline_rounded,
              color: BColor.amber,
              text: widget.client.harnessHint.isNotEmpty
                  ? 'Remote control offline — ${widget.client.harnessHint}'
                  : 'Remote control is not available for this harness',
            ),
          if (_pendingHere != null)
            PendingApprovalCard(
              approval: _pendingHere!,
              busy: _approvalBusy,
              canAnswer: _canSend,
              onChoose: (label) => _answer(label),
            ),
          if (_canSend)
            ComposerBar(
              controller: _composer,
              focusNode: _composerFocus,
              hasText: _hasText,
              working: _working,
              busy: _controlBusy,
              enabled: _controlAvailable,
              modelLabel: _chipModel,
              reasoningLabel: _chipReasoning,
              hint: _working ? 'Send a follow-up message' : 'Ask the agent to do something',
              onChanged: (v) {
                final has = v.trim().isNotEmpty;
                if (has != _hasText) setState(() => _hasText = has);
              },
              onSend: _send,
              onStop: _interrupt,
              onModelTap: _canModels ? _openModelSheet : null,
            )
          else
            _NoticeBar(
              icon: _accessLost ? Icons.lock_rounded : Icons.lock_outline_rounded,
              color: _accessLost ? BColor.red : BColor.amber,
              text: _accessLost
                  ? 'Access revoked — this device was disconnected on the PC. Go back and request access again.'
                  : 'View only — this device is not allowed to send tasks or answer approvals',
            ),
          _StatusBar(
            projectName: widget.projectName,
            contextTokens: meta?.contextTokens,
            totalEntries: _totalEntries,
            queuedCount: meta?.queuedCount ?? 0,
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 36, color: BColor.muted),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5, color: BColor.dim),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(150, 42)),
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_blocks.isEmpty) {
      return const Center(
        child: Text('This session has no messages yet', style: TextStyle(fontSize: 14, color: BColor.muted)),
      );
    }
    final hasOlderButton = _nextOlder != null;
    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 4, bottom: 18),
      itemCount: _blocks.length + (hasOlderButton ? 1 : 0),
      itemBuilder: (context, index) {
        if (hasOlderButton && index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 14),
            child: Center(
              child: TextButton.icon(
                onPressed: _loadingOlder ? null : _loadOlder,
                icon: _loadingOlder
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.expand_more_rounded, size: 18),
                label: Text(_loadingOlder ? 'Loading…' : 'Load older messages'),
                style: TextButton.styleFrom(foregroundColor: BColor.dim),
              ),
            ),
          );
        }
        final block = _blocks[index - (hasOlderButton ? 1 : 0)];
        return BlockView(
          key: ValueKey(block['id'] ?? index),
          block: block,
          client: widget.client,
          onOpenSession: _openSubSession,
        );
      },
    );
  }
}

class _NoticeBar extends StatelessWidget {
  const _NoticeBar({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: const BoxDecoration(
        color: BColor.panel,
        border: Border(top: BorderSide(color: BColor.border)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 7),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 11.5, color: color)),
          ),
        ],
      ),
    );
  }
}

class _SessionStatusDot extends StatelessWidget {
  const _SessionStatusDot(this.meta, {this.pending = false});

  final SessionMeta meta;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    Color? color;
    if (meta.isAwaitingApproval || pending) {
      color = BColor.amber;
    } else if (meta.isWorking) {
      color = BColor.accent;
    }
    if (color == null) return const SizedBox.shrink();
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _ApprovalBanner extends StatelessWidget {
  const _ApprovalBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: BColor.amber.withValues(alpha: 0.12),
        border: const Border(bottom: BorderSide(color: BColor.border)),
      ),
      child: const Row(
        children: [
          Icon(Icons.hourglass_top_rounded, size: 15, color: BColor.amber),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'The agent is waiting for your approval',
              style: TextStyle(fontSize: 12.5, color: BColor.amber),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.projectName,
    this.contextTokens,
    this.totalEntries,
    this.queuedCount = 0,
  });

  final String projectName;
  final int? contextTokens;
  final int? totalEntries;
  final int queuedCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BColor.bg,
        border: Border(top: BorderSide(color: BColor.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  projectName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: BColor.muted),
                ),
              ),
              if (queuedCount > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.playlist_add_rounded, size: 13, color: BColor.accent),
                      const SizedBox(width: 3),
                      Text(
                        '$queuedCount queued',
                        style: const TextStyle(fontSize: 11.5, color: BColor.accent),
                      ),
                    ],
                  ),
                ),
              if (totalEntries != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    '$totalEntries entries',
                    style: const TextStyle(fontSize: 11.5, color: BColor.muted),
                  ),
                ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: BColor.muted, width: 1.4),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                formatTokens(contextTokens),
                style: const TextStyle(fontSize: 11.5, color: BColor.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
