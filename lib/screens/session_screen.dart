import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart' show SpeechRecognitionError;
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../api.dart';
import '../app_settings.dart';
import '../auto_compact.dart';
import '../control_text.dart';
import '../drafts.dart';
import '../events.dart';
import '../models.dart';
import '../notification_center.dart';
import '../platform_native.dart';
import '../reconnect_flow.dart';
import '../slash_commands.dart';
import '../theme.dart';
import '../transcript.dart';
import '../updater.dart';
import '../widgets/attachments_sheet.dart';
import '../widgets/auto_compact_sheet.dart';
import '../widgets/block_view.dart';
import '../widgets/composer.dart';
import '../widgets/limits_sheet.dart';
import '../widgets/markdown.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/model_sheet.dart';
import '../widgets/queue_panel.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/shell_mode_sheet.dart';
import '../widgets/slash_command_panel.dart';
import '../widgets/update_dialog.dart';
import '../widgets/voice_problem_dialog.dart';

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
  bool _pollWanted = false;
  String? _error;
  Timer? _timer;

  // Live events (SSE): while the stream is open there is no polling timer.
  late final GatewayEvents _events;
  final List<StreamSubscription<dynamic>> _eventSubs = [];

  // Expanded state of the work-trace groups / "Reasoned" / tool details.
  // Kept here (not in widget State) and keyed by stable entry keys, so an
  // opened section stays open when the agent appends new blocks.
  final Set<String> _openGroups = {};
  final Set<String> _openReasoning = {};
  final Set<String> _openTools = {};

  // Remote control state (CDP bridge)
  ControlStatus? _control;
  bool _controlPolling = false;
  bool _accessLost = false; // the PC revoked this device (e.g. Stop in the overlay)
  bool _reconnecting = false;
  bool _reconnectInFlight = false;
  Timer? _autoReconnectTimer;
  DateTime? _autoReconnectUntil;
  bool _controlBusy = false; // sending / stopping
  bool _approvalBusy = false;
  bool _hasText = false;
  ModelsResult? _modelsCache;
  bool _stickToBottom = false;
  bool _wasAtBottomOnFocus = false;

  // "Jump to latest" pill: the user scrolled up and new blocks keep arriving.
  bool _atBottom = true;
  int _unseenCount = 0;

  // Composer drafts (per session, persisted across app restarts)
  Timer? _draftTimer;

  // Send queue (Bionic only; polled when the harness supports it)
  List<QueueItem> _queueItems = const [];
  bool _queueSupported = true;
  bool _queueExpanded = true;
  bool _queuePolling = false;
  String? _queueBusyId;
  String? _queueBusyAction;

  // Files from the user's or the host's storage, waiting for the next message
  static const int _maxAttachments = 8;
  final List<UploadedFile> _pendingAttachments = [];

  // Voice dictation (device speech recognition)
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechInit = false;
  bool _speechStarting = false;
  bool _voiceListening = false;
  String _voiceBase = '';

  // Shell-command approval policy change in flight
  bool _shellBusy = false;

  // Per-session auto-compact: the sheet edits it, NotificationCenter sends the
  // /compact command once the session context reaches the threshold.
  AutoCompactConfig _autoCompact = AutoCompactConfig.disabled;

  // Harness slash commands (Bionic's "/" menu) loaded on the first "/" typed
  List<SlashCommand> _slashCommands = const [];
  bool _slashLoaded = false;
  bool _slashLoading = false;
  bool _slashSupported = true;
  bool _slashWasActive = false;
  DateTime _slashLastAttempt = DateTime.fromMillisecondsSinceEpoch(0);

  // App version shown in the drawer next to "Check for updates".
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _autoCompact = AutoCompactStore.load(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
    _load();
    _bindEvents();
    _pollControl();
    _pollQueue();
    UpdateService.currentVersion().then((v) {
      if (mounted) setState(() => _appVersion = v);
    });
    _composerFocus.addListener(_onFocusChanged);
    final draft = DraftStore.load(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
    if (draft.isNotEmpty) {
      _composer.text = draft;
      _hasText = true;
    }
    _scroll.addListener(_onScroll);
    _events.focus(widget.projectId, widget.sessionId);
    _syncPolling();
  }

  void _onScroll() {
    final nb = _nearBottom;
    if (nb == _atBottom) return;
    if (!mounted) return;
    setState(() {
      _atBottom = nb;
      if (nb) _unseenCount = 0;
    });
  }

  void _jumpToLatest() {
    setState(() => _unseenCount = 0);
    if (!_scroll.hasClients) return;
    if (_nearBottom) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    } else {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _copyText(String text) {
    if (text.trim().isEmpty) return;
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    _toast('Copied');
  }

  void _saveDraftSoon() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 400), () {
      DraftStore.save(
        widget.prefs,
        widget.client.baseUrl,
        widget.projectId,
        widget.sessionId,
        _composer.text,
      );
    });
  }

  void _clearDraft() {
    _draftTimer?.cancel();
    _draftTimer = null;
    unawaited(DraftStore.clear(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId));
  }

  // ---------------------------------------------------------------------------
  // Live events (SSE): session.updated / control.status / queue / revoked
  // ---------------------------------------------------------------------------

  void _bindEvents() {
    _events = widget.client.events;
    _events.state.addListener(_onEventsState);
    _eventSubs.add(_events.sessionUpdated.listen((ev) {
      if (!mounted) return;
      if (ev.projectId != widget.projectId || ev.sessionId != widget.sessionId) return;
      _poll();
    }));
    _eventSubs.add(_events.controlStatus.listen((st) {
      if (!mounted) return;
      _applyControl(st);
    }));
    _eventSubs.add(_events.queue.listen((ev) {
      if (!mounted) return;
      if (ev.projectId != widget.projectId || ev.sessionId != widget.sessionId) return;
      _applyQueue(ev.queue);
    }));
    _eventSubs.add(_events.revoked.listen((_) {
      if (!mounted) return;
      _markAccessLost();
    }));
    _events.start();
  }

  void _onEventsState() {
    if (!mounted) return;
    if (_events.state.value == EventsState.revoked) {
      _markAccessLost();
      return;
    }
    setState(() {});
    _syncPolling();
  }

  // The PC stopped remote control (■ Stop in the overlay). Cancel every timer
  // and stop talking to the PC: a single successful poll after ✕ Keep would
  // light the PC overlay up again even though the screen still says
  // "Disconnected".
  void _markAccessLost() {
    if (!mounted) return;
    _timer?.cancel();
    _timer = null;
    final wasLost = _accessLost;
    if (!_accessLost || _control != ControlStatus.offline) {
      setState(() {
        _accessLost = true;
        _control = ControlStatus.offline;
      });
    }
    unawaited(StopHoldStore.mark(widget.prefs, widget.client.baseUrl));
    if (AppSettings.autoReconnectAfterStop(widget.prefs)) {
      if (!wasLost || _autoReconnectUntil == null) {
        _autoReconnectUntil = DateTime.now().add(const Duration(seconds: 75));
      }
      _scheduleAutoReconnect();
    }
  }

  // The periodic poll is a fallback for gateways without SSE (or while the
  // stream is down). When the stream is live the screen is event-driven.
  void _syncPolling() {
    if (_accessLost || _events.isLive) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(const Duration(milliseconds: 2500), (_) {
      _poll();
      _pollControl();
      _pollQueue();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _autoReconnectTimer?.cancel();
    _draftTimer?.cancel();
    if (_composer.text.isNotEmpty) {
      unawaited(DraftStore.save(
        widget.prefs,
        widget.client.baseUrl,
        widget.projectId,
        widget.sessionId,
        _composer.text,
      ));
    }
    _scroll.removeListener(_onScroll);
    _events.state.removeListener(_onEventsState);
    for (final s in _eventSubs) {
      s.cancel();
    }
    _eventSubs.clear();
    if (_events.isFocusedOn(widget.projectId, widget.sessionId)) {
      _events.focus(null, null);
    }
    try {
      _speech.cancel();
    } catch (_) {}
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
      _pollQueue();
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 401) _markAccessLost();
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _scrollToBottomSoon() {
    if (_unseenCount != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _unseenCount != 0) setState(() => _unseenCount = 0);
      });
    }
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
        s.reasoning != m.reasoning ||
        s.shellMode != m.shellMode;
  }

  Future<void> _poll() async {
    // _head can be null for an empty chat (new chat in a non-Bionic adapter);
    // still poll so the first message shows up without leaving the screen.
    if (_accessLost) return;
    if (_polling) {
      _pollWanted = true;
      return;
    }
    if (_loading || _loadingOlder || !mounted) return;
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
        final hadBlocks = _blocks.isNotEmpty;
        // Merge the fresh newest page with any older pages the user already
        // loaded: everything before the first overlapping block is older.
        final freshIds = <String>{
          for (final b in page.blocks)
            if (b['id'] is String) b['id'] as String,
        };
        final oldIds = <String>{
          for (final b in _blocks)
            if (b['id'] is String) b['id'] as String,
        };
        final newCount = wasBottom
            ? 0
            : page.blocks.where((b) => b['id'] is String && !oldIds.contains(b['id'])).length;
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
          if (hadBlocks && !wasBottom && newCount > 0) _unseenCount += newCount;
        });
        if (wasBottom) _scrollToBottomSoon();
      } else if (page.session != null) {
        if (_metaDiffers(page.session!)) {
          setState(() => _meta = page.session);
        }
      }
    } catch (e) {
      if (e is ApiException && e.statusCode == 401) _markAccessLost();
      // Otherwise keep the last good state; the next tick will retry.
    } finally {
      _polling = false;
      if (_pollWanted && mounted && !_accessLost) {
        _pollWanted = false;
        _poll();
      }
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

  void _applyControl(ControlStatus st) {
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
  }

  Future<void> _pollControl() async {
    if (_controlPolling || !mounted || _accessLost) return;
    _controlPolling = true;
    try {
      final st = await widget.client.controlStatus();
      if (!mounted) return;
      _applyControl(st);
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.statusCode == 401) {
        _markAccessLost();
      } else if (_control == null) {
        setState(() => _control = ControlStatus.offline);
      }
    } finally {
      _controlPolling = false;
    }
  }

  bool get _controlAvailable => _control == null || _control!.available;

  // ---------------------------------------------------------------------------
  // Reconnect after Stop in the overlay: sign back in with the remembered
  // device key (no password). Only on an explicit tap or with the setting on.
  // ---------------------------------------------------------------------------

  /// Drops the composer focus (and closes the keyboard) before a menu, sheet or
  /// dialog opens. Otherwise the route remembers the composer as the
  /// "previously focused" child and focuses it again when the overlay closes,
  /// popping the keyboard up on its own.
  void _dismissKeyboard() {
    if (_composerFocus.hasFocus) {
      _composerFocus.unfocus(disposition: UnfocusDisposition.scope);
    }
  }

  void _openAppSettings() {
    _dismissKeyboard();
    showAppSettingsSheet(context, prefs: widget.prefs, onChanged: _onSettingsChanged);
  }

  void _onSettingsChanged() {
    if (!mounted || !_accessLost) return;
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
      if (!mounted || !_accessLost) return;
      if (!AppSettings.autoReconnectAfterStop(widget.prefs)) return;
      final limit = _autoReconnectUntil;
      if (limit != null && DateTime.now().isAfter(limit)) return;
      // Paused while a sheet/dialog is on top (or another route covers it);
      // the timer keeps ticking so it resumes once this screen is in front.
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
            ? 'The PC still does not let this device in. Wait for the PC to release it (✕ Keep) and tap Reconnect again. If access was revoked, go back and request it again with the password.'
            : 'Cannot reconnect: ${result.error ?? 'unknown error'}';
        _toast(msg);
      }
      return;
    }
    _cancelAutoReconnect();
    setState(() {
      _accessLost = false;
      _reconnecting = false;
      _error = null;
      _loading = _blocks.isEmpty && _meta == null;
    });
    widget.client.events.restart();
    _syncPolling();
    if (_loading) {
      _load();
    } else {
      _poll();
      _pollControl();
      _pollQueue();
    }
    _toast('Reconnected');
  }

  bool get _canSend => !_accessLost && widget.client.can('send') && widget.client.harnessCan('send');
  bool get _canModels => !_accessLost && widget.client.can('models') && widget.client.harnessCan('models');
  bool get _canShellMode => !_accessLost && widget.client.harnessCan('shellMode') && _meta?.shellMode != null;
  bool get _canAutoCompact => _canSend && widget.client.harnessCan('slashCommands');
  bool get _slashEnabled => _canSend && _slashSupported && widget.client.harnessCan('slashCommands');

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

  // ---------------------------------------------------------------------------
  // Slash commands: "/" opens the harness command list; built-in commands
  // (e.g. /compact) are run through the harness menu, not sent as text
  // ---------------------------------------------------------------------------

  void _onComposerChanged(String v) {
    final has = v.trim().isNotEmpty;
    final slash = _slashEnabled && v.startsWith('/') && !v.contains('\n');
    if (has != _hasText || slash || _slashWasActive) {
      setState(() => _hasText = has);
    }
    _slashWasActive = slash;
    if (has) {
      _saveDraftSoon();
    } else {
      _draftTimer?.cancel();
      _draftTimer = null;
    }
    if (slash && !_slashLoaded && !_slashLoading && DateTime.now().difference(_slashLastAttempt) > const Duration(seconds: 4)) {
      _loadSlashCommands();
    }
  }

  Future<void> _loadSlashCommands() async {
    if (_slashLoading || !_slashEnabled) return;
    _slashLoading = true;
    _slashLastAttempt = DateTime.now();
    try {
      final r = await widget.client.slashCommands(projectId: widget.projectId, sessionId: widget.sessionId);
      if (!mounted) return;
      setState(() {
        if (!r.supported) {
          _slashSupported = false;
          _slashLoaded = true;
        } else if (r.ok) {
          if (r.commands.isNotEmpty) _slashCommands = r.commands;
          _slashLoaded = true;
        }
      });
    } catch (_) {
      // Keep the list empty; typing "/" again retries after a short pause.
    } finally {
      _slashLoading = false;
    }
  }

  void _pickSlashCommand(SlashCommand cmd) {
    final text = cmd.takesArgs ? '${cmd.keyword} ' : cmd.keyword;
    _composer.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() => _hasText = true);
    _composerFocus.requestFocus();
  }

  Future<void> _runSlashCommand(SlashCommand cmd, String args) async {
    if (!_canSend) {
      _toast('This device is not allowed to send tasks');
      return;
    }
    if (_controlBusy) return;
    if (_voiceListening) await _stopVoice();
    if (!mounted) return;
    setState(() => _controlBusy = true);
    final body = <String, dynamic>{
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'command': cmd.id,
    };
    if (args.isNotEmpty) body['text'] = args;
    final r = await widget.client.controlPost('slash_command', body);
    if (!mounted) return;
    if (r.ok) {
      _composer.clear();
      _clearDraft();
      _stickToBottom = true;
      setState(() {
        _hasText = false;
        _controlBusy = false;
        _pendingAttachments.clear();
      });
      if (r.ui == 'card') {
        _toast('${cmd.label} is open in Bionic on the PC — finish the choices there');
      } else if (r.ui == 'template') {
        _toast('${cmd.label} is ready in the Bionic composer on the PC — finish and send it there');
      } else if (cmd.id == 'rename') {
        _toast(r.verified ? 'Renamed this chat to “$args”' : 'Rename requested');
      } else {
        _toast('${cmd.label}: command sent to Bionic');
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _poll();
      _pollControl();
      _pollQueue();
      await Future<void>.delayed(const Duration(milliseconds: 900));
      _poll();
      _pollControl();
    } else {
      setState(() => _controlBusy = false);
      _toast(controlErrorText(r.error, fallback: 'Could not run the command'));
      _pollControl();
    }
  }

  Widget? _buildSlashPanel() {
    if (!_slashEnabled || _pendingAttachments.isNotEmpty) return null;
    final raw = _composer.text;
    if (!raw.startsWith('/')) return null;
    if (raw.contains('\n') || raw.contains('\t')) return null;
    final input = parseSlashInput(raw);
    if (input != null) {
      final cmd = findSlashCommand(_slashCommands, input.key);
      if (cmd != null && (cmd.takesArgs || input.args.isEmpty)) {
        return SlashCommandPanel(active: cmd, activeArgs: input.args);
      }
      if (input.args.isNotEmpty) return null;
    }
    if (raw.contains(' ')) return null;
    if (!_slashLoaded) return const SlashCommandPanel(loading: true);
    final items = filterSlashCommands(_slashCommands, raw.substring(1));
    if (items.isEmpty) return null;
    return SlashCommandPanel(commands: items, query: raw.substring(1), onTap: _pickSlashCommand);
  }

  Future<void> _send() async {
    if (!_canSend) {
      _toast('This device is not allowed to send tasks');
      return;
    }
    final text = _composer.text.trim();
    final files = List<UploadedFile>.of(_pendingAttachments);
    if ((text.isEmpty && files.isEmpty) || _controlBusy) return;
    if (files.isEmpty && _slashEnabled && text.startsWith('/')) {
      if (!_slashLoaded) await _loadSlashCommands();
      if (!mounted) return;
      final plan = planSlashSend(_slashCommands, text);
      switch (plan.kind) {
        case SlashSendKind.run:
          await _runSlashCommand(plan.command!, plan.args);
          return;
        case SlashSendKind.needArgs:
          final c = plan.command!;
          _toast('Add a ${c.args} after ${c.keyword} — e.g. ${c.keyword} Project notes');
          return;
        case SlashSendKind.pick:
          _toast('Pick a command from the list above');
          return;
        case SlashSendKind.message:
          break;
      }
    }
    if (_voiceListening) await _stopVoice();
    if (!mounted) return;
    setState(() => _controlBusy = true);
    final body = <String, dynamic>{
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'text': text,
    };
    if (files.isNotEmpty) {
      // User storage files travel by id ({id}), host storage files by path ({hostPath}).
      body['attachments'] = [for (final f in files) f.toPromptJson()];
    }
    final r = await widget.client.controlPost('prompt', body);
    if (!mounted) return;
    if (r.ok) {
      _composer.clear();
      _clearDraft();
      _stickToBottom = true;
      setState(() {
        _hasText = false;
        _controlBusy = false;
        _pendingAttachments.clear();
      });
      if (r.queued) _toast('Added to send queue');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _poll();
      _pollControl();
      _pollQueue();
      await Future<void>.delayed(const Duration(milliseconds: 900));
      _poll();
      _pollQueue();
    } else {
      setState(() => _controlBusy = false);
      _toast(controlErrorText(r.error, fallback: 'Could not send the message'));
      _pollControl();
    }
  }

  // ---------------------------------------------------------------------------
  // Send queue: list, Send now, Steer, Edit, Delete
  // ---------------------------------------------------------------------------

  void _applyQueue(QueuePayload q) {
    if (!mounted) return;
    if (!q.supported) {
      if (_queueSupported || _queueItems.isNotEmpty) {
        setState(() {
          _queueSupported = false;
          _queueItems = const [];
        });
      }
      return;
    }
    final prev = _queueItems;
    var same = _queueSupported && prev.length == q.items.length;
    if (same) {
      for (var i = 0; i < prev.length; i++) {
        final a = prev[i];
        final b = q.items[i];
        if (a.id != b.id ||
            a.text != b.text ||
            a.isSteering != b.isSteering ||
            a.attachments != b.attachments ||
            a.scheduledForTimestamp != b.scheduledForTimestamp) {
          same = false;
          break;
        }
      }
    }
    if (!same) {
      setState(() {
        _queueSupported = true;
        _queueItems = q.items;
      });
    }
  }

  Future<void> _pollQueue() async {
    if (_queuePolling || !mounted || _accessLost || !widget.client.harnessCan('queue')) return;
    _queuePolling = true;
    try {
      final q = await widget.client.queue(widget.projectId, widget.sessionId);
      if (!mounted) return;
      _applyQueue(q);
    } catch (_) {
      // Keep the last good queue; the next tick retries.
    } finally {
      _queuePolling = false;
    }
  }

  Future<void> _queueAction(
    QueueItem item,
    String action, {
    Map<String, dynamic> extra = const {},
    String? busyAction,
  }) async {
    if (_queueBusyId != null) return;
    if (!_canSend) {
      _toast('This device is not allowed to manage the queue');
      return;
    }
    setState(() {
      _queueBusyId = item.id;
      _queueBusyAction = busyAction ?? action;
    });
    final r = await widget.client.controlPost(action, {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'queuedUserTurnId': item.id,
      ...extra,
    });
    if (!mounted) return;
    setState(() {
      _queueBusyId = null;
      _queueBusyAction = null;
    });
    if (r.ok) {
      if (action == 'queue_send_now') {
        _stickToBottom = true;
        if (r.warning == 'queue_copy_remains') {
          _toast('Sent, but a copy is still in the queue — remove it manually.');
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
      _pollQueue();
      _poll();
      _pollControl();
    } else {
      _toast(controlErrorText(r.error, fallback: 'Could not update the queue'));
      _pollQueue();
      _pollControl();
    }
  }

  Future<void> _queueRemove(QueueItem item) async {
    await _queueAction(item, 'queue_remove', busyAction: 'remove');
  }

  Future<void> _queueSteer(QueueItem item) async {
    await _queueAction(
      item,
      'queue_steer',
      extra: {'steering': !item.isSteering},
      busyAction: 'steer',
    );
  }

  Future<void> _queueSendNow(QueueItem item) async {
    if (_working) {
      _dismissKeyboard();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: BColor.panel,
          title: const Text('Send now?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          content: const Text(
            'This stops the current turn and sends this queued message right away. The rest of the queue stays queued.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(128, 42)),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Stop and send'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await _queueAction(item, 'queue_send_now', busyAction: 'send');
  }

  Future<void> _queueEdit(QueueItem item) async {
    _dismissKeyboard();
    final ctrl = TextEditingController(text: item.text);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BColor.panel,
        title: const Text('Edit queued message', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(hintText: tr(ctx, 'Message text')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 42)),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (res == null || res.isEmpty || res == item.text.trim()) return;
    if (!mounted) return;
    await _queueAction(item, 'queue_edit', extra: {'text': res}, busyAction: 'edit');
  }

  // ---------------------------------------------------------------------------
  // Attachments: pick files from the user's storage (phone uploads) or the
  // host's storage (folders on the PC), then attach them to the next message
  // ---------------------------------------------------------------------------

  Future<void> _openAttachmentsSheet() async {
    if (_controlBusy) return;
    if (!_canSend) {
      _toast('This device is not allowed to send attachments');
      return;
    }
    if (!widget.client.harnessCan('attachments')) {
      _toast('This harness does not support attachments');
      return;
    }
    if (_pendingAttachments.length >= _maxAttachments) {
      _toast('Up to $_maxAttachments attachments per message');
      return;
    }
    _dismissKeyboard();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AttachmentsSheet(
        client: widget.client,
        alreadyAttached: {for (final f in _pendingAttachments) f.key},
        maxAttachments: _maxAttachments,
        onAttach: _addPendingAttachment,
        onDetach: _detachPendingAttachment,
      ),
    );
  }

  bool _addPendingAttachment(UploadedFile f) {
    if (_pendingAttachments.length >= _maxAttachments) return false;
    if (_pendingAttachments.any((x) => x.key == f.key)) return true;
    setState(() => _pendingAttachments.add(f));
    return true;
  }

  void _detachPendingAttachment(UploadedFile f) {
    if (!mounted) return;
    setState(() => _pendingAttachments.removeWhere((x) => x.key == f.key));
  }

  void _removeAttachment(UploadedFile f) => _detachPendingAttachment(f);

  // ---------------------------------------------------------------------------
  // Voice dictation (device speech recognition)
  // ---------------------------------------------------------------------------

  Future<void> _stopVoice() async {
    try {
      await _speech.stop();
    } catch (_) {}
    if (mounted) setState(() => _voiceListening = false);
  }

  Future<void> _toggleVoice() async {
    if (_voiceListening) {
      await _stopVoice();
      return;
    }
    if (_speechStarting || !_canSend) return;
    setState(() => _speechStarting = true);
    try {
      if (!_speechInit) {
        final ok = await _speech.initialize(onStatus: _onSpeechStatus, onError: _onSpeechError);
        _speechInit = ok;
        if (!ok) {
          if (!mounted) return;
          setState(() => _speechStarting = false);
          _toast('Speech recognition is not available on this device. Enable Google speech services or use the keyboard.');
          return;
        }
      }
      if (!mounted) return;
      _voiceBase = _composer.text;
      final base = _voiceBase;
      await _speech.listen(
        onResult: (r) {
          if (!mounted) return;
          final words = r.recognizedWords.trim();
          final joined = base.trim().isEmpty ? words : (words.isEmpty ? base : '${base.trimRight()} $words');
          _composer.value = TextEditingValue(
            text: joined,
            selection: TextSelection.collapsed(offset: joined.length),
          );
          final has = joined.trim().isNotEmpty;
          if (has != _hasText) setState(() => _hasText = has);
        },
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: stt.ListenMode.dictation,
        ),
      );
      if (!mounted) return;
      setState(() {
        _speechStarting = false;
        _voiceListening = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _speechStarting = false;
        _voiceListening = false;
      });
      _toast('Speech recognition is not available on this device');
    }
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;
    if (status == 'done' || status == 'notListening') {
      if (_voiceListening) setState(() => _voiceListening = false);
    }
  }

  void _onSpeechError(SpeechRecognitionError err) {
    if (!mounted) return;
    if (_voiceListening || _speechStarting) {
      setState(() {
        _voiceListening = false;
        _speechStarting = false;
      });
    }
    final msg = err.errorMsg;
    if (msg == 'error_permission') {
      // ERROR_INSUFFICIENT_PERMISSIONS from the speech recognizer: find out if
      // it is our microphone, the system privacy switch or the recognizer app.
      _handleVoicePermissionError();
      return;
    }
    if (msg.isNotEmpty && msg != 'error_no_match' && msg != 'error_speech_timeout') {
      _toast('Voice input error: $msg');
    }
  }

  Future<void> _handleVoicePermissionError() async {
    final diag = await NativePlatform.speechDiagnose();
    if (!mounted) return;
    if (diag == null) {
      _toast('Voice input error: error_permission');
      return;
    }
    if (!diag.recordAudio) {
      // The permission was revoked (or auto-revoked by the system): ask again right away.
      final ok = await NativePlatform.requestRecordAudio();
      if (!mounted) return;
      if (ok) {
        _toggleVoice();
        return;
      }
    }
    final retry = await showVoiceProblemDialog(context, diag);
    if (!mounted) return;
    if (retry) _toggleVoice();
  }

  // ---------------------------------------------------------------------------
  // Auto-compact (per session)
  // ---------------------------------------------------------------------------

  Future<void> _openAutoCompactSheet() async {
    if (!_canAutoCompact) {
      _toast('This device is not allowed to send tasks');
      return;
    }
    _dismissKeyboard();
    final saved = await showModalBottomSheet<AutoCompactConfig>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => AutoCompactSheet(config: _autoCompact, currentTokens: _meta?.contextTokens),
    );
    if (saved == null || !mounted) return;
    setState(() => _autoCompact = saved);
    if (saved.enabled) {
      await AutoCompactStore.save(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId, saved);
    } else {
      await AutoCompactStore.clear(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
    }
    NotificationCenter.current?.autoCompactChanged(widget.projectId, widget.sessionId);
    if (!mounted) return;
    _toast(saved.enabled
        ? 'Auto-compact: on at ${formatTokens(saved.threshold)} tokens'
        : 'Auto-compact: off');
  }

  // ---------------------------------------------------------------------------
  // Shell-command approval policy
  // ---------------------------------------------------------------------------

  Future<void> _openShellSheet() async {
    if (!widget.client.can('admin')) {
      _toast('This device is not allowed to change shell command settings');
      return;
    }
    if (_shellBusy) return;
    final current = _meta?.shellMode ?? 'autoReview';
    _dismissKeyboard();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => ShellModeSheet(current: current),
    );
    if (chosen == null || !mounted || chosen == current) return;
    setState(() => _shellBusy = true);
    final r = await widget.client.controlPost('shell_mode', {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'mode': chosen,
    });
    if (!mounted) return;
    setState(() => _shellBusy = false);
    if (r.ok) {
      final mode = r.shellMode.isNotEmpty ? r.shellMode : chosen;
      setState(() => _meta = _meta?.copyWith(shellMode: mode));
      _toast('Shell mode: ${shellModeInfo(mode).label}');
      _poll();
      _pollControl();
    } else {
      _toast(controlErrorText(r.error, fallback: 'Could not change the shell mode'));
      _poll();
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
    _dismissKeyboard();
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
          decoration: InputDecoration(hintText: tr(ctx, 'Tell the agent what to do instead…')),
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
    _dismissKeyboard();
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

  Future<void> _openSubSession(String sessionId) async {
    await Navigator.of(context).push(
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
    if (mounted) _events.focus(widget.projectId, widget.sessionId);
  }

  void _toggleExpanded(Set<String> set, String key) {
    setState(() {
      if (!set.add(key)) set.remove(key);
    });
  }

  // ---------------------------------------------------------------------------
  // Navigation drawer (same menu as on the Home screen)
  // ---------------------------------------------------------------------------

  void _closeMenu() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) _scaffoldKey.currentState!.closeDrawer();
  }

  void _onDrawerChanged(bool isOpen) {
    if (isOpen) return;
    // Closing the menu: the drawer's FocusScope would hand focus back to the
    // composer (the "previously focused" child) and pop the keyboard up on its
    // own. Drop the drawer's focus with the scope disposition so the route
    // keeps focus itself and nothing is restored to the text field.
    final f = FocusManager.instance.primaryFocus;
    if (f != null && f != _composerFocus) {
      f.unfocus(disposition: UnfocusDisposition.scope);
    }
  }

  void _goToConnect({String? url}) {
    openConnectScreen(context, widget.prefs, widget.client, url: url);
  }

  Future<void> _disconnect() async {
    _dismissKeyboard();
    await handleDisconnect(context, client: widget.client, prefs: widget.prefs);
  }

  void _openConnectionInfo() {
    _dismissKeyboard();
    showConnectionSheet(
      context,
      client: widget.client,
      prefs: widget.prefs,
      hostname: ConnectionStore.load(widget.prefs)?.hostname,
      onReconnect: () => _accessLost ? _reconnect() : _load(),
    );
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final meta = _meta;
    final slashPanel = _buildSlashPanel();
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
        onShowSettings: _openAppSettings,
        onCheckUpdates: () {
          _dismissKeyboard();
          runUpdateCheck(context, widget.prefs);
        },
        onShowLimits: () {
          _dismissKeyboard();
          showLimitsSheet(context, client: widget.client);
        },
        appVersion: _appVersion,
      ),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
      onDrawerChanged: _onDrawerChanged,
      appBar: AppBar(
        toolbarHeight: 60,
        leadingWidth: 96,
        leading: Row(
          children: [
            IconButton(
              tooltip: tr(context, 'Back'),
              icon: const Icon(Icons.arrow_back_rounded, color: BColor.dim),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            IconButton(
              tooltip: tr(context, 'Menu'),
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
            tooltip: tr(context, 'Refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _accessLost ? _reconnect : _load,
          ),
        ],
      ),
      body: Column(
        children: [
          if (meta?.isAwaitingApproval == true) const _ApprovalBanner(),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: _buildBody()),
                if (!_atBottom && !_loading && _blocks.isNotEmpty)
                  Positioned(
                    right: 12,
                    bottom: 10,
                    child: _JumpToLatestPill(
                      count: _unseenCount,
                      onTap: _jumpToLatest,
                    ),
                  ),
              ],
            ),
          ),
          if (_pendingElsewhere)
            _NoticeBar(
              icon: Icons.hourglass_top_rounded,
              color: BColor.amber,
              text: _control!.activeTitle.isNotEmpty
                  ? 'Approval needed in another chat: ${_control!.activeTitle}'
                  : 'Approval needed in another chat',
            ),
          if (!_controlAvailable && !_accessLost)
            _NoticeBar(
              icon: Icons.info_outline_rounded,
              color: BColor.amber,
              text: widget.client.harnessHint.isNotEmpty
                  ? 'Remote control offline — ${widget.client.harnessHint}'
                  : 'Remote control is not available for this harness',
            ),
          if (_queueSupported && _queueItems.isNotEmpty)
            QueuePanel(
              items: _queueItems,
              expanded: _queueExpanded,
              canAct: _canSend,
              working: _working,
              busyId: _queueBusyId,
              busyAction: _queueBusyAction,
              onToggle: () => setState(() => _queueExpanded = !_queueExpanded),
              onSendNow: _queueSendNow,
              onSteer: _queueSteer,
              onEdit: _queueEdit,
              onRemove: _queueRemove,
            ),
          if (_pendingHere != null)
            PendingApprovalCard(
              approval: _pendingHere!,
              busy: _approvalBusy,
              canAnswer: _canSend,
              onChoose: (label) => _answer(label),
            ),
          if (_canSend && slashPanel != null) slashPanel,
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
              attachments: _pendingAttachments,
              onRemoveAttachment: _removeAttachment,
              onAttachTap: widget.client.harnessCan('attachments') ? _openAttachmentsSheet : null,
              onVoiceTap: _toggleVoice,
              voiceBusy: _speechStarting,
              voiceListening: _voiceListening,
              autoCompact: _canAutoCompact ? _autoCompact : null,
              onAutoCompactTap: _openAutoCompactSheet,
              shellMode: _canShellMode ? (meta?.shellMode ?? 'autoReview') : null,
              onShellTap: _openShellSheet,
              onChanged: _onComposerChanged,
              onSend: _send,
              onStop: _interrupt,
              onModelTap: _canModels ? _openModelSheet : null,
            )
          else
            _NoticeBar(
              icon: _accessLost ? Icons.lock_rounded : Icons.lock_outline_rounded,
              color: _accessLost ? BColor.red : BColor.amber,
              text: _accessLost
                  ? 'Disconnected — remote control was stopped on the PC.'
                  : 'View only — this device is not allowed to send tasks or answer approvals',
              action: _accessLost
                  ? TextButton.icon(
                      key: const ValueKey('session-reconnect'),
                      onPressed: _reconnecting ? null : _reconnect,
                      icon: _reconnecting
                          ? const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(strokeWidth: 2, color: BColor.dim),
                            )
                          : const Icon(Icons.refresh_rounded, size: 16),
                      label: Text(_reconnecting ? 'Reconnecting…' : 'Reconnect'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    )
                  : null,
            ),
          _StatusBar(
            projectName: widget.projectName,
            contextTokens: meta?.contextTokens,
            totalEntries: _totalEntries,
            queuedCount: meta?.queuedCount ?? 0,
            live: _events.isLive,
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
    final items = buildTranscriptItems(_blocks);
    final lastIndex = items.length - 1;
    return ListView.builder(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 4, bottom: 18),
      itemCount: items.length + (hasOlderButton ? 1 : 0),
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
        final i = index - (hasOlderButton ? 1 : 0);
        final item = items[i];
        return KeyedSubtree(
          key: ValueKey('item:${item.key}'),
          child: _buildTranscriptItem(item, isLast: i == lastIndex),
        );
      },
    );
  }

  Widget _buildTranscriptItem(TranscriptItem item, {required bool isLast}) {
    switch (item) {
      case UserItem():
        return BlockView(
          block: item.block,
          client: widget.client,
          onOpenSession: _openSubSession,
          onCopyText: _copyText,
        );
      case BlockItem():
        return BlockView(block: item.block, client: widget.client, onOpenSession: _openSubSession);
      case TextItem():
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 3, 12, 3),
          child: AppMarkdown(item.text, onLongPress: () => _copyText(item.text)),
        );
      case TurnSummaryItem():
        return TurnSummaryLine(durationMs: item.durationMs);
      case WorkGroupItem():
        final working = isLast && _working && item.durationMs == null;
        return WorkGroupView(
          group: item,
          client: widget.client,
          expanded: _openGroups.contains(item.key),
          onToggle: () => _toggleExpanded(_openGroups, item.key),
          working: working,
          reasoningExpanded: (k) => _openReasoning.contains(k),
          onToggleReasoning: (k) => _toggleExpanded(_openReasoning, k),
          callExpanded: (k) => _openTools.contains(k),
          onToggleCall: (k) => _toggleExpanded(_openTools, k),
          onOpenSession: _openSubSession,
        );
    }
  }
}

class _JumpToLatestPill extends StatelessWidget {
  const _JumpToLatestPill({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = count > 0 ? '$count new ${count == 1 ? 'message' : 'messages'}' : 'Jump to latest';
    return Material(
      color: BColor.panelHi,
      elevation: 4,
      shadowColor: Colors.black54,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: count > 0 ? BColor.accent : BColor.borderHi),
      ),
      child: InkWell(
        key: const Key('session-jump-latest'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.arrow_downward_rounded, size: 16, color: count > 0 ? BColor.accent : BColor.dim),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: count > 0 ? BColor.text : BColor.dim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeBar extends StatelessWidget {
  const _NoticeBar({required this.icon, required this.color, required this.text, this.action});

  final IconData icon;
  final Color color;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(14, 7, action == null ? 14 : 6, 7),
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
          if (action != null) ...[const SizedBox(width: 6), action!],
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
    this.live = false,
  });

  final String projectName;
  final int? contextTokens;
  final int? totalEntries;
  final int queuedCount;

  /// True while the SSE stream is open (updates arrive as events, not polls).
  final bool live;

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
              Tooltip(
                message: tr(context, live ? 'Live updates' : 'Polling'),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: live ? BColor.accent : null,
                    border: live ? null : Border.all(color: BColor.muted, width: 1.4),
                  ),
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
