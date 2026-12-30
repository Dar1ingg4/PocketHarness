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
import '../chat_prefs.dart';
import '../control_text.dart';
import '../drafts.dart';
import '../events.dart';
import '../link_actions.dart';
import '../link_target.dart';
import '../models.dart';
import '../notification_center.dart';
import '../outbox.dart';
import '../platform_native.dart';
import '../quick_phrases.dart';
import '../reconnect_flow.dart';
import '../slash_commands.dart';
import '../theme.dart';
import '../transcript.dart';
import '../update_center.dart';
import '../updater.dart';
import '../widgets/attachments_sheet.dart';
import '../widgets/auto_compact_sheet.dart';
import '../widgets/block_view.dart';
import '../widgets/composer.dart';
import '../widgets/limits_sheet.dart';
import '../widgets/local_file_sheet.dart';
import '../widgets/markdown.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/model_sheet.dart';
import '../widgets/outbox_panel.dart';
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
    this.initialText = '',
    this.initialAttachments = const [],
    this.embedded = false,
  });

  final ApiClient client;
  final SharedPreferences prefs;
  final String projectId;
  final String projectName;
  final String sessionId;
  final String? initialTitle;

  /// Text to put into the composer when the screen opens (share target).
  final String initialText;

  /// Files already uploaded on the PC to attach to the first message.
  final List<UploadedFile> initialAttachments;

  /// Shown inside HomeScreen's two-pane layout: no back arrow.
  final bool embedded;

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

  // In-chat search: filters the transcript to matching items.
  bool _searchOpen = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _searchQuery = '';

  // Delayed sends stored on the PC.
  List<ScheduledMessage> _scheduled = const [];
  String? _scheduledBusyId;
  bool _scheduling = false;
  Timer? _scheduledTimer;

  // Share target / pasted attachments waiting for the user to send them.
  bool _pasting = false;
  StreamSubscription<String>? _networkSub;

  // Quick phrases shown above the keyboard.
  List<QuickPhrase> _quickPhrases = const [];
  bool _muted = false;
  bool _exporting = false;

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

  // Offline outbox: messages written while the PC was unreachable (outbox.dart)
  List<OutboxItem> _outbox = const [];
  bool _outboxExpanded = true;
  bool _outboxFlushing = false;
  String? _outboxBusyId;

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

  // Local-file tab opened from a link in chat. Minimizing the sheet leaves a
  // thin strip under the composer until the file tab is closed for good.
  LinkTarget? _fileTab;
  bool _fileTabMinimized = false;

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
    _quickPhrases = QuickPhraseStore.load(widget.prefs);
    _muted = ChatPrefsStore.isMuted(widget.prefs, widget.projectId, widget.sessionId);
    _outbox = OutboxStore.forSession(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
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
    if (widget.initialText.trim().isNotEmpty) {
      final base = _composer.text.trim();
      _composer.text = base.isEmpty ? widget.initialText : '$base\n${widget.initialText}';
      _hasText = true;
    }
    for (final f in widget.initialAttachments) {
      if (_pendingAttachments.length >= _maxAttachments) break;
      if (!_pendingAttachments.any((x) => x.key == f.key)) _pendingAttachments.add(f);
    }
    _scroll.addListener(_onScroll);
    _events.focus(widget.projectId, widget.sessionId);
    _syncPolling();
    _networkSub = NativePlatform.networkChanges.listen((_) {
      if (!mounted || _accessLost) return;
      if (!_events.isLive) widget.client.events.restart();
      _poll();
      _pollControl();
      _pollQueue();
      _loadScheduled();
    });
    _scheduledTimer = Timer.periodic(const Duration(seconds: 20), (_) => _loadScheduled());
    _loadScheduled();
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
    if (_events.state.value == EventsState.live) unawaited(_flushOutbox());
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
    _scheduledTimer?.cancel();
    _networkSub?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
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
      _loadScheduled();
      unawaited(_flushOutbox());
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
      // The PC answered: deliver the messages that were waiting offline.
      if (_outbox.isNotEmpty && !_outboxFlushing && !_accessLost) unawaited(_flushOutbox());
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

  /// Downloads the whole chat from the gateway (Markdown or JSON) and opens
  /// the system share sheet (Save to Files, Drive, Telegram, ...). When the
  /// share sheet is not available the document is copied to the clipboard.
  Future<void> _exportChat(String format) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final out = await widget.client.exportSession(widget.projectId, widget.sessionId, format: format);
      if (!mounted) return;
      final mime = out.format == 'json' ? 'application/json' : 'text/markdown';
      final shared = await NativePlatform.shareDocument(name: out.fileName, text: out.text, mime: mime);
      if (!mounted) return;
      if (!shared) {
        await Clipboard.setData(ClipboardData(text: out.text));
        if (!mounted) return;
        _toast('Chat copied to the clipboard');
      }
    } catch (e) {
      if (!mounted) return;
      _toast('Could not export the chat: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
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
        _toast('${cmd.label}: command sent');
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
    } else if (r.network) {
      // No connection to the PC: keep the message in the offline outbox and
      // send it automatically once the chat reaches the PC again.
      await OutboxStore.add(
        widget.prefs,
        baseUrl: widget.client.baseUrl,
        projectId: widget.projectId,
        sessionId: widget.sessionId,
        text: text,
        attachments: [for (final f in files) f.toPromptJson()],
      );
      if (!mounted) return;
      _composer.clear();
      _clearDraft();
      setState(() {
        _hasText = false;
        _controlBusy = false;
        _pendingAttachments.clear();
        _outbox = OutboxStore.forSession(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
      });
      _toast('No connection — the message will be sent when the PC is reachable');
    } else {
      setState(() => _controlBusy = false);
      _toast(controlErrorText(r.error, fallback: 'Could not send the message'));
      _pollControl();
    }
  }

  // ---------------------------------------------------------------------------
  // Offline outbox: deliver the waiting messages when the PC answers again
  // ---------------------------------------------------------------------------

  Future<void> _flushOutbox() async {
    if (_outboxFlushing || _accessLost || !mounted) return;
    final pending = OutboxStore.forSession(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
    if (pending.isEmpty) {
      if (_outbox.isNotEmpty) setState(() => _outbox = const []);
      return;
    }
    if (_outbox.length != pending.length) setState(() => _outbox = pending);
    _outboxFlushing = true;
    var sent = 0;
    var keepWaiting = false;
    for (final item in pending) {
      if (!mounted || _accessLost) break;
      setState(() => _outboxBusyId = item.id);
      final body = <String, dynamic>{
        'projectId': widget.projectId,
        'sessionId': widget.sessionId,
        'text': item.text,
      };
      if (item.attachments.isNotEmpty) body['attachments'] = item.attachments;
      final r = await widget.client.controlPost('prompt', body);
      if (!mounted) break;
      if (r.ok) {
        await OutboxStore.remove(widget.prefs, item.id);
        sent++;
        continue;
      }
      if (r.network) {
        keepWaiting = true;
        break;
      }
      // The PC answered with an error: drop the message instead of retrying forever.
      await OutboxStore.remove(widget.prefs, item.id);
      _toast(controlErrorText(r.error, fallback: 'Could not send the waiting message'));
    }
    _outboxFlushing = false;
    if (!mounted) return;
    setState(() {
      _outboxBusyId = null;
      _outbox = OutboxStore.forSession(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId);
    });
    if (sent > 0) {
      _toast(sent == 1 ? 'Waiting message sent' : 'Sent $sent waiting messages');
      _stickToBottom = true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      _poll();
      _pollControl();
      _pollQueue();
      await Future<void>.delayed(const Duration(milliseconds: 900));
      _poll();
    }
    if (keepWaiting) return;
  }

  Future<void> _removeOutbox(OutboxItem item) async {
    await OutboxStore.remove(widget.prefs, item.id);
    if (!mounted) return;
    setState(() => _outbox = OutboxStore.forSession(widget.prefs, widget.client.baseUrl, widget.projectId, widget.sessionId));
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

  /// Moves a queued message up (-1) or down (+1). Bionic's queue has no drag
  /// and drop, so the bridge removes and re-adds the changed suffix of the queue.
  Future<void> _queueMove(QueueItem item, int delta) async {
    if (_queueBusyId != null) return;
    if (!_canSend) {
      _toast('This device is not allowed to manage the queue');
      return;
    }
    if (item.hasAttachments) {
      _toast('Messages with attachments cannot be moved on the phone — reorder them on the PC.');
      return;
    }
    final normal = _queueItems.where((x) => !x.isScheduled).toList();
    final from = normal.indexWhere((x) => x.id == item.id);
    if (from < 0) return;
    final to = (from + delta).clamp(0, normal.length - 1);
    if (to == from) return;
    setState(() {
      _queueBusyId = item.id;
      _queueBusyAction = delta < 0 ? 'up' : 'down';
    });
    final r = await widget.client.controlPost('queue_move', {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'queuedUserTurnId': item.id,
      'toIndex': to,
    });
    if (!mounted) return;
    setState(() {
      _queueBusyId = null;
      _queueBusyAction = null;
    });
    if (r.ok) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      await _pollQueue();
      _poll();
      _pollControl();
    } else {
      _toast(controlErrorText(r.error, fallback: 'Could not reorder the queue'));
      _pollQueue();
      _pollControl();
    }
  }

  // ---------------------------------------------------------------------------
  // Delayed sends (send later): the job lives on the PC, so it fires even when
  // the phone is offline. The list below the queue can cancel them.
  // ---------------------------------------------------------------------------

  Future<void> _loadScheduled() async {
    if (!mounted || _accessLost || !_canSend) return;
    try {
      final items = await widget.client.scheduledMessages(projectId: widget.projectId, sessionId: widget.sessionId);
      if (!mounted) return;
      var same = items.length == _scheduled.length;
      if (same) {
        for (var i = 0; i < items.length; i++) {
          if (items[i].id != _scheduled[i].id || items[i].sendAt != _scheduled[i].sendAt || items[i].text != _scheduled[i].text) {
            same = false;
            break;
          }
        }
      }
      if (!same) setState(() => _scheduled = items);
    } catch (_) {
      // Keep the last good list; the next tick retries.
    }
  }

  Future<void> _cancelScheduled(ScheduledMessage item) async {
    if (_scheduledBusyId != null) return;
    if (!_canSend) {
      _toast('This device is not allowed to manage scheduled messages');
      return;
    }
    setState(() => _scheduledBusyId = item.id);
    final ok = await widget.client.cancelScheduled(item.id);
    if (!mounted) return;
    setState(() => _scheduledBusyId = null);
    if (ok) {
      setState(() => _scheduled = _scheduled.where((x) => x.id != item.id).toList());
      _toast('Scheduled send cancelled');
    } else {
      _toast('Could not cancel the scheduled send');
      await _loadScheduled();
    }
  }

  Future<void> _openSendLaterSheet() async {
    if (!_canSend) {
      _toast('This device is not allowed to send tasks');
      return;
    }
    if (_controlBusy || _scheduling) return;
    if (_composer.text.trim().isEmpty && _pendingAttachments.isEmpty) {
      _toast('Type a message first, then pick when to send it');
      return;
    }
    _dismissKeyboard();
    final now = DateTime.now();
    final tomorrow9 = DateTime(now.year, now.month, now.day).add(const Duration(days: 1, hours: 9));
    final option = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: BColor.panel,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
              child: Row(
                children: [
                  Icon(Icons.schedule_send_rounded, size: 18, color: BColor.amber),
                  const SizedBox(width: 8),
                  Text('Send later', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
                ],
              ),
            ),
            for (final o in [
              ('15m', 'In 15 minutes', Icons.timer_outlined),
              ('1h', 'In 1 hour', Icons.schedule_rounded),
              ('3h', 'In 3 hours', Icons.schedule_rounded),
              ('tomorrow', 'Tomorrow at 9:00', Icons.wb_twilight_rounded),
              ('custom', 'Pick date and time…', Icons.edit_calendar_outlined),
            ])
              ListTile(
                key: ValueKey('send-later-${o.$1}'),
                dense: true,
                leading: Icon(o.$3, size: 20, color: BColor.dim),
                title: Text(o.$2, style: TextStyle(fontSize: 14.5, color: BColor.text)),
                onTap: () => Navigator.of(ctx).pop(o.$1),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
    if (option == null || !mounted) return;
    DateTime? when;
    switch (option) {
      case '15m':
        when = DateTime.now().add(const Duration(minutes: 15));
      case '1h':
        when = DateTime.now().add(const Duration(hours: 1));
      case '3h':
        when = DateTime.now().add(const Duration(hours: 3));
      case 'tomorrow':
        when = tomorrow9;
      case 'custom':
        final day = await showDatePicker(
          context: context,
          initialDate: DateTime.now().add(const Duration(hours: 1)),
          firstDate: DateTime.now(),
          lastDate: DateTime.now().add(const Duration(days: 30)),
        );
        if (day == null || !mounted) return;
        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
        );
        if (time == null) return;
        when = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    }
    if (when == null) return;
    if (when.isBefore(DateTime.now().add(const Duration(seconds: 30)))) {
      _toast('Pick a time in the future');
      return;
    }
    await _scheduleSend(when);
  }

  Future<void> _scheduleSend(DateTime when) async {
    if (!_canSend || _scheduling) return;
    final text = _composer.text.trim();
    final files = List<UploadedFile>.of(_pendingAttachments);
    if (text.isEmpty && files.isEmpty) return;
    if (_voiceListening) await _stopVoice();
    if (!mounted) return;
    setState(() => _scheduling = true);
    final res = await widget.client.schedulePrompt(
      projectId: widget.projectId,
      sessionId: widget.sessionId,
      text: text,
      sendAt: when.millisecondsSinceEpoch,
      attachments: files,
    );
    if (!mounted) return;
    setState(() => _scheduling = false);
    if (res.ok) {
      _composer.clear();
      _clearDraft();
      setState(() {
        _hasText = false;
        _pendingAttachments.clear();
      });
      _toast('Scheduled for ${formatScheduleTime(when)}');
      await _loadScheduled();
    } else {
      _toast(controlErrorText(res.error, fallback: 'Could not schedule the message'));
    }
  }

  // ---------------------------------------------------------------------------
  // Composer helpers: quick phrases, clipboard image, chat mute, in-chat search
  // ---------------------------------------------------------------------------

  void _applyQuickPhrase(QuickPhrase p) {
    final cur = _composer.text;
    final text = cur.trim().isEmpty ? p.text : '${cur.trimRight()} ${p.text}';
    _composer.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    final has = text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
    _composerFocus.requestFocus();
  }

  Future<void> _pasteClipboardImage() async {
    if (_pasting || !_canSend) return;
    if (!widget.client.can('userFiles') || !widget.client.harnessCan('attachments')) {
      _toast('This device is not allowed to attach files');
      return;
    }
    if (_pendingAttachments.length >= _maxAttachments) {
      _toast('Up to $_maxAttachments attachments per message');
      return;
    }
    final img = await NativePlatform.clipboardImage();
    if (img == null) {
      if (mounted) _toast('No image in the clipboard');
      return;
    }
    if (!mounted) return;
    setState(() => _pasting = true);
    try {
      final bytes = await img.readBytes();
      final f = await widget.client.uploadFile(name: img.name, bytes: bytes, mime: img.mime);
      if (!mounted) return;
      _addPendingAttachment(f);
      _toast('Image pasted');
    } catch (e) {
      if (mounted) _toast('Could not paste the image: $e');
    } finally {
      if (mounted) setState(() => _pasting = false);
    }
  }

  Future<void> _toggleMute() async {
    final next = !_muted;
    await ChatPrefsStore.setMuted(widget.prefs, widget.projectId, widget.sessionId, next);
    if (!mounted) return;
    setState(() => _muted = next);
    NotificationCenter.current?.muteChanged(widget.projectId, widget.sessionId);
    _toast(next ? 'Chat muted — only approvals and finished alerts' : 'Chat unmuted');
  }

  void _toggleSearch() {
    _dismissKeyboard();
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) {
        _searchQuery = '';
        _searchCtrl.clear();
      }
    });
    if (_searchOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
    }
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
    if (isOpen) {
      // Opening the swipe menu: light the "Update available" row right away
      // from the cache and refresh a stale answer silently.
      unawaited(UpdateCenter.instance.refreshIfStale(widget.prefs));
      return;
    }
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
  // Links in chat: web links ask first and open in the browser; links to files
  // on the PC open in the file tab at the bottom of the session
  // ---------------------------------------------------------------------------

  void _onMarkdownLink(String text, String? href) {
    final target = classifyLink(
      href,
      gatewayBaseUrl: widget.client.baseUrl,
      workingDirectory: _meta?.workingDirectory,
    );
    switch (target.kind) {
      case LinkTargetKind.ignore:
        return;
      case LinkTargetKind.external:
        unawaited(_confirmExternalLink(target.url));
      case LinkTargetKind.gatewayFile:
      case LinkTargetKind.hostFile:
        unawaited(_openFileTab(target));
    }
  }

  Future<void> _confirmExternalLink(String url) async {
    if (!mounted) return;
    _dismissKeyboard();
    final uri = Uri.tryParse(url);
    final isWeb = uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('external-link-dialog'),
        backgroundColor: BColor.panel,
        title: Text(
          tr(ctx, 'Open external link?'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isWeb
                  ? 'This link leads to an external site. It will open in your browser:'
                  : 'This link opens outside PocketHarness:',
              style: TextStyle(fontSize: 13.5, height: 1.4, color: BColor.dim),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: BColor.codeBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: BColor.border),
              ),
              child: SelectableText(
                url,
                key: const ValueKey('external-link-url'),
                style: TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.35, color: BColor.text),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            key: const ValueKey('external-link-open'),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 42)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(isWeb ? 'Open in browser' : 'Open'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (uri == null) {
      _toast('Could not open the link');
      return;
    }
    final launched = await openExternalLink(uri);
    if (!launched && mounted) _toast('Could not open the link');
  }

  Future<void> _openFileTab(LinkTarget target) async {
    if (!mounted) return;
    _dismissKeyboard();
    setState(() {
      _fileTab = target;
      _fileTabMinimized = false;
    });
    await _presentFileTab();
  }

  Future<void> _presentFileTab() async {
    final target = _fileTab;
    if (target == null || !mounted) return;
    if (_fileTabMinimized) setState(() => _fileTabMinimized = false);
    final result = await showFileTabSheet(context, client: widget.client, target: target);
    if (!mounted) return;
    if (!identical(_fileTab, target)) return; // another file was opened meanwhile
    if (result == FileTabResult.close) {
      setState(() {
        _fileTab = null;
        _fileTabMinimized = false;
      });
    } else {
      // Minimized (or swiped away): the strip under the composer keeps the file.
      setState(() => _fileTabMinimized = true);
    }
  }

  void _closeFileTab() {
    setState(() {
      _fileTab = null;
      _fileTabMinimized = false;
    });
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
        leadingWidth: widget.embedded ? 48 : 96,
        leading: Row(
          children: [
            if (!widget.embedded)
              IconButton(
                tooltip: tr(context, 'Back'),
                icon: Icon(Icons.arrow_back_rounded, color: BColor.dim),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            IconButton(
              tooltip: tr(context, 'Menu'),
              icon: Icon(Icons.menu_rounded, color: BColor.dim),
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
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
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
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w400, color: BColor.dim),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('session-mute'),
            tooltip: tr(context, _muted ? 'Unmute chat' : 'Mute chat'),
            icon: Icon(
              _muted ? Icons.notifications_off_outlined : Icons.notifications_none_rounded,
              size: 21,
              color: _muted ? BColor.amber : BColor.dim,
            ),
            onPressed: _toggleMute,
          ),
          IconButton(
            key: const ValueKey('session-search'),
            tooltip: tr(context, 'Search in this chat'),
            icon: Icon(
              _searchOpen ? Icons.search_off_rounded : Icons.search_rounded,
              size: 21,
              color: _searchOpen ? BColor.accent : BColor.dim,
            ),
            onPressed: _toggleSearch,
          ),
          IconButton(
            tooltip: tr(context, 'Refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _accessLost ? _reconnect : _load,
          ),
          if (_exporting)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            )
          else
            PopupMenuButton<String>(
              key: const ValueKey('session-export-menu'),
              tooltip: tr(context, 'Export chat'),
              icon: Icon(Icons.ios_share_rounded, size: 21, color: BColor.dim),
              onSelected: _exportChat,
              itemBuilder: (ctx) => [
                PopupMenuItem<String>(
                  key: const ValueKey('session-export-md'),
                  value: 'md',
                  child: const Text('Export as Markdown (.md)'),
                ),
                PopupMenuItem<String>(
                  key: const ValueKey('session-export-json'),
                  value: 'json',
                  child: const Text('Export as JSON (.json)'),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          if (meta?.isAwaitingApproval == true) const _ApprovalBanner(),
          if (_searchOpen) _buildSearchBar(context),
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
          if (_outbox.isNotEmpty)
            OutboxPanel(
              items: _outbox,
              expanded: _outboxExpanded,
              sending: _outboxFlushing,
              busyId: _outboxBusyId,
              onToggle: () => setState(() => _outboxExpanded = !_outboxExpanded),
              onRemove: _removeOutbox,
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
              onMoveUp: (item) => _queueMove(item, -1),
              onMoveDown: (item) => _queueMove(item, 1),
            ),
          if (_canSend && _scheduled.isNotEmpty)
            ScheduledPanel(
              items: _scheduled,
              canAct: _canSend,
              busyId: _scheduledBusyId,
              onCancel: _cancelScheduled,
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
              quickPhrases: _quickPhrases,
              onQuickPhrase: _applyQuickPhrase,
              onSendLaterTap: _openSendLaterSheet,
              scheduling: _scheduling,
              onPasteImage:
                  widget.client.can('userFiles') && widget.client.harnessCan('attachments') ? _pasteClipboardImage : null,
              pasteBusy: _pasting,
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
                          ? SizedBox(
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
          if (_fileTab != null && _fileTabMinimized)
            LocalFileStrip(
              target: _fileTab!,
              onExpand: _presentFileTab,
              onClose: _closeFileTab,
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

  Widget _buildSearchBar(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final count = q.isEmpty
        ? 0
        : buildTranscriptItems(_blocks).where((it) => transcriptItemText(it).toLowerCase().contains(q)).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 4),
      decoration: BoxDecoration(
        color: BColor.panel,
        border: Border(bottom: BorderSide(color: BColor.border)),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 18, color: BColor.dim),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              key: const ValueKey('session-search-field'),
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: (v) => setState(() => _searchQuery = v),
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 14, color: BColor.text),
              decoration: InputDecoration(
                hintText: tr(context, 'Search in this chat'),
                hintStyle: TextStyle(fontSize: 14, color: BColor.muted),
                filled: false,
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (q.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                count == 0 ? '0' : '$count',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: count == 0 ? BColor.red : BColor.dim),
              ),
            ),
          IconButton(
            tooltip: tr(context, 'Close search'),
            icon: Icon(Icons.close_rounded, size: 18, color: BColor.dim),
            onPressed: _toggleSearch,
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
              Icon(Icons.cloud_off_rounded, size: 36, color: BColor.muted),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: BColor.dim),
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
      return Center(
        child: Text('This session has no messages yet', style: TextStyle(fontSize: 14, color: BColor.muted)),
      );
    }
    final q = _searchQuery.trim().toLowerCase();
    final allItems = buildTranscriptItems(_blocks);
    final items = q.isEmpty
        ? allItems
        : allItems.where((it) => transcriptItemText(it).toLowerCase().contains(q)).toList();
    if (items.isEmpty && q.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No messages in this chat match “${_searchQuery.trim()}”',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: BColor.dim),
          ),
        ),
      );
    }
    final hasOlderButton = q.isEmpty && _nextOlder != null;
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
          onLinkTap: _onMarkdownLink,
        );
      case BlockItem():
        return BlockView(
          block: item.block,
          client: widget.client,
          onOpenSession: _openSubSession,
          onLinkTap: _onMarkdownLink,
        );
      case TextItem():
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 3, 12, 3),
          child: AppMarkdown(item.text, onLongPress: () => _copyText(item.text), onLinkTap: _onMarkdownLink),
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
      decoration: BoxDecoration(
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
        border: Border(bottom: BorderSide(color: BColor.border)),
      ),
      child: Row(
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
      decoration: BoxDecoration(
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
                  style: TextStyle(fontSize: 11.5, color: BColor.muted),
                ),
              ),
              if (queuedCount > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.playlist_add_rounded, size: 13, color: BColor.accent),
                      const SizedBox(width: 3),
                      Text(
                        '$queuedCount queued',
                        style: TextStyle(fontSize: 11.5, color: BColor.accent),
                      ),
                    ],
                  ),
                ),
              if (totalEntries != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    '$totalEntries entries',
                    style: TextStyle(fontSize: 11.5, color: BColor.muted),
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
                style: TextStyle(fontSize: 11.5, color: BColor.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
