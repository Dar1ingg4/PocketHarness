// Lightweight models for the PocketHarness gateway JSON API.

int _asInt(dynamic v) => v is num ? v.toInt() : 0;
int? _asIntOrNull(dynamic v) => v is num ? v.toInt() : null;
String _asString(dynamic v, [String fallback = '']) => v == null ? fallback : v.toString();
String? _asStringOrNull(dynamic v) => v?.toString();
bool _asBool(dynamic v) => v == true;

class HealthInfo {
  const HealthInfo({
    required this.hostname,
    required this.version,
    required this.projects,
    this.platform,
    this.harnessId = '',
    this.harnessName = '',
    this.harnessHint = '',
    this.capabilities = const {},
    this.adapters = const [],
  });

  final String hostname;
  final String version;
  final int projects;
  final String? platform;

  /// Harness adapter behind the gateway (empty for older gateways).
  final String harnessId;
  final String harnessName;
  final String harnessHint;
  final Set<String> capabilities;
  final List<Map<String, dynamic>> adapters;

  factory HealthInfo.fromJson(Map<String, dynamic> j) {
    final h = j['harness'] is Map ? Map<String, dynamic>.from(j['harness'] as Map) : const <String, dynamic>{};
    final caps = ((h['capabilities'] as List?) ?? const []).map((e) => e.toString()).toSet();
    final ads = ((j['adapters'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return HealthInfo(
      hostname: _asString(j['hostname'], 'PC'),
      version: _asString(j['version'], '?'),
      projects: _asInt(j['projects']),
      platform: _asStringOrNull(j['platform']),
      harnessId: _asString(h['id']),
      harnessName: _asString(h['name']),
      harnessHint: _asString(h['offlineHint']),
      capabilities: caps,
      adapters: ads,
    );
  }
}

class ProjectInfo {
  const ProjectInfo({
    required this.id,
    required this.name,
    required this.projectType,
    required this.sessionCount,
    required this.subSessionCount,
    required this.totalSessions,
    this.lastActivity,
  });

  final String id;
  final String name;
  final String projectType;
  final int sessionCount;
  final int subSessionCount;
  final int totalSessions;
  final int? lastActivity;

  factory ProjectInfo.fromJson(Map<String, dynamic> j) => ProjectInfo(
        id: _asString(j['id']),
        name: _asString(j['name'], 'Project'),
        projectType: _asString(j['projectType'], 'regular'),
        sessionCount: _asInt(j['sessionCount']),
        subSessionCount: _asInt(j['subSessionCount']),
        totalSessions: _asInt(j['totalSessions']),
        lastActivity: _asIntOrNull(j['lastActivity']),
      );
}

class SessionMeta {
  const SessionMeta({
    required this.id,
    required this.title,
    required this.explicitName,
    required this.updatedAt,
    required this.isTransient,
    required this.isTemporary,
    required this.hasUnread,
    required this.queuedCount,
    required this.status,
    required this.childrenCount,
    this.parentSessionId,
    this.companionSessionAs,
    this.model,
    this.modelDisplay,
    this.reasoning,
    this.contextTokens,
    this.workingDirectory,
    this.preview,
    this.headType,
    this.shellMode,
  });

  final String id;
  final String title;
  final bool explicitName;
  final int updatedAt;
  final bool isTransient;
  final bool isTemporary;
  final String? parentSessionId;
  final String? companionSessionAs;
  final bool hasUnread;
  final int queuedCount;
  final String status;
  final int childrenCount;
  final String? model;
  final String? modelDisplay;
  final String? reasoning;
  final int? contextTokens;
  final String? workingDirectory;
  final String? preview;
  final String? headType;

  /// Shell-command approval policy of the session: off | manualReview |
  /// autoReview | allowAll. Null when the gateway does not report it.
  final String? shellMode;

  bool get isWorking => status == 'working' || status == 'awaiting_approval';
  bool get isAwaitingApproval => status == 'awaiting_approval';

  SessionMeta copyWith({String? shellMode}) => SessionMeta(
        id: id,
        title: title,
        explicitName: explicitName,
        updatedAt: updatedAt,
        isTransient: isTransient,
        isTemporary: isTemporary,
        hasUnread: hasUnread,
        queuedCount: queuedCount,
        status: status,
        childrenCount: childrenCount,
        parentSessionId: parentSessionId,
        companionSessionAs: companionSessionAs,
        model: model,
        modelDisplay: modelDisplay,
        reasoning: reasoning,
        contextTokens: contextTokens,
        workingDirectory: workingDirectory,
        preview: preview,
        headType: headType,
        shellMode: shellMode ?? this.shellMode,
      );

  factory SessionMeta.fromJson(Map<String, dynamic> j) => SessionMeta(
        id: _asString(j['id']),
        title: _asString(j['title'], 'New chat'),
        explicitName: _asBool(j['explicitName']),
        updatedAt: _asInt(j['updatedAt']),
        isTransient: _asBool(j['isTransient']),
        isTemporary: _asBool(j['isTemporary']),
        parentSessionId: _asStringOrNull(j['parentSessionId']),
        companionSessionAs: _asStringOrNull(j['companionSessionAs']),
        hasUnread: _asBool(j['hasUnread']),
        queuedCount: _asInt(j['queuedCount']),
        status: _asString(j['status'], 'idle'),
        childrenCount: _asInt(j['childrenCount']),
        model: _asStringOrNull(j['model']),
        modelDisplay: _asStringOrNull(j['modelDisplay']),
        reasoning: _asStringOrNull(j['reasoning']),
        contextTokens: _asIntOrNull(j['contextTokens']),
        workingDirectory: _asStringOrNull(j['workingDirectory']),
        preview: _asStringOrNull(j['preview']),
        headType: _asStringOrNull(j['headType']),
        shellMode: _asStringOrNull(j['shellMode']),
      );
}

class SessionsPayload {
  const SessionsPayload({
    required this.projectId,
    required this.projectName,
    required this.sessions,
    required this.mainCount,
    required this.transientCount,
  });

  final String projectId;
  final String projectName;
  final List<SessionMeta> sessions;
  final int mainCount;
  final int transientCount;

  factory SessionsPayload.fromJson(Map<String, dynamic> j) {
    final project = Map<String, dynamic>.from((j['project'] as Map?) ?? const {});
    final counts = Map<String, dynamic>.from((j['counts'] as Map?) ?? const {});
    final list = ((j['sessions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => SessionMeta.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return SessionsPayload(
      projectId: _asString(project['id']),
      projectName: _asString(project['name']),
      sessions: list,
      mainCount: _asInt(counts['main']),
      transientCount: _asInt(counts['transient']),
    );
  }
}

// ---------------------------------------------------------------------------
// Remote control (CDP bridge)
// ---------------------------------------------------------------------------

class ControlComposerInfo {
  const ControlComposerInfo({
    required this.sessionId,
    required this.primaryLabel,
    required this.editorText,
    required this.model,
    required this.reasoning,
  });

  final String sessionId;
  final String primaryLabel; // Send | Interrupt | Add to send queue
  final String editorText;
  final String model;
  final String reasoning;

  bool get isInterrupt => primaryLabel == 'Interrupt';
  bool get isQueue => primaryLabel.toLowerCase().contains('queue');

  factory ControlComposerInfo.fromJson(Map<String, dynamic> j) => ControlComposerInfo(
        sessionId: _asString(j['sessionId']),
        primaryLabel: _asString(j['primaryLabel']),
        editorText: _asString(j['editorText']),
        model: _asString(j['model']),
        reasoning: _asString(j['reasoning']),
      );
}

class PendingApproval {
  const PendingApproval({
    required this.title,
    required this.description,
    required this.question,
    required this.choices,
  });

  final String title;
  final String description;
  final String question;
  final List<String> choices;

  String get signature => '$title|$question|${choices.join('~')}';

  factory PendingApproval.fromJson(Map<String, dynamic> j) => PendingApproval(
        title: _asString(j['title']),
        description: _asString(j['description']),
        question: _asString(j['question']),
        choices: ((j['choices'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

class ControlStatus {
  const ControlStatus({
    required this.ok,
    required this.available,
    required this.connected,
    this.error,
    this.active = false,
    this.composer,
    this.pending,
    this.tabs = const [],
  });

  final bool ok;
  final bool available; // CDP port reachable
  final bool connected;
  final String? error;
  final bool active;
  final ControlComposerInfo? composer;
  final PendingApproval? pending;
  final List<String> tabs;

  bool get usable => ok && available && active;
  String get activeSessionId => composer?.sessionId ?? '';
  String get activeTitle => tabs.isEmpty ? '' : tabs.first;

  static const offline = ControlStatus(ok: false, available: false, connected: false);

  factory ControlStatus.fromJson(Map<String, dynamic> j) {
    final ui = j['ui'] is Map ? Map<String, dynamic>.from(j['ui'] as Map) : const <String, dynamic>{};
    return ControlStatus(
      ok: _asBool(j['ok']),
      available: _asBool(j['available']),
      connected: _asBool(j['connected']),
      error: _asStringOrNull(j['error']) ?? _asStringOrNull(ui['error']),
      active: _asBool(ui['active']),
      composer: ui['composer'] is Map ? ControlComposerInfo.fromJson(Map<String, dynamic>.from(ui['composer'] as Map)) : null,
      pending: ui['pending'] is Map ? PendingApproval.fromJson(Map<String, dynamic>.from(ui['pending'] as Map)) : null,
      tabs: ((ui['tabs'] as List?) ?? const []).map((e) => e.toString()).toList(),
    );
  }
}

class ModelOption {
  const ModelOption({required this.name, required this.selected});

  final String name;
  final bool selected;

  factory ModelOption.fromJson(Map<String, dynamic> j) => ModelOption(
        name: _asString(j['name']),
        selected: _asBool(j['selected']),
      );
}

class ModelsResult {
  const ModelsResult({
    required this.ok,
    this.error,
    this.models = const [],
    this.reasoningCurrent = '',
    this.reasoningLevels = const [],
    this.composerModel = '',
    this.composerReasoning = '',
    this.composerSessionId = '',
  });

  final bool ok;
  final String? error;
  final List<ModelOption> models;
  final String reasoningCurrent;
  final List<String> reasoningLevels;
  final String composerModel;
  final String composerReasoning;
  final String composerSessionId;

  factory ModelsResult.fromJson(Map<String, dynamic> j) {
    final r = j['reasoning'] is Map ? Map<String, dynamic>.from(j['reasoning'] as Map) : const <String, dynamic>{};
    final c = j['composer'] is Map ? Map<String, dynamic>.from(j['composer'] as Map) : const <String, dynamic>{};
    return ModelsResult(
      ok: _asBool(j['ok']),
      error: _asStringOrNull(j['error']),
      models: ((j['models'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ModelOption.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      reasoningCurrent: _asString(r['current']),
      reasoningLevels: ((r['levels'] as List?) ?? const []).map((e) => e.toString()).toList(),
      composerModel: _asString(c['model']),
      composerReasoning: _asString(c['reasoning']),
      composerSessionId: _asString(c['sessionId']),
    );
  }
}

class ControlResult {
  const ControlResult({
    required this.ok,
    this.error,
    this.action = '',
    this.queued = false,
    this.cleared = false,
    this.choice = '',
    this.choices = const [],
    this.sessionId = '',
    this.model = '',
    this.reasoning = '',
    this.verified = false,
    this.active = '',
    this.sentNow = false,
    this.removed = false,
    this.warning = '',
    this.shellMode = '',
    this.ui = '',
    this.slashCommand = '',
    this.slashLabel = '',
    this.moved = false,
    this.sourceRetained = false,
    this.project,
    this.detail = '',
    this.network = false,
  });

  final bool ok;
  final String? error;

  /// True when the request never reached the PC (no connection, timeout):
  /// used by the offline outbox to keep the message instead of dropping it.
  final bool network;
  final String action; // "Send" | "Add to send queue" (prompt)
  final bool queued;
  final bool cleared;
  final String choice;
  final List<String> choices;
  final String sessionId; // new_chat
  final String model;
  final String reasoning;
  final bool verified;
  final String active;

  /// queue_send_now: the message went out as a new turn.
  final bool sentNow;

  /// queue_send_now / queue_remove: the queue entry is gone (confirmed).
  final bool removed;

  /// Non-fatal notice from a successful action (e.g. queue_copy_remains).
  final String warning;

  /// shell_mode: the policy now stored for the session.
  final String shellMode;

  /// slash_command: which UI the command opened in the harness on the PC —
  /// "direct" (ran), "dialog" (filled, e.g. rename), "card" (Code Review wizard),
  /// "template" (a command chip was inserted into the composer on the PC).
  final String ui;

  /// slash_command: id of the command that ran (e.g. "compact").
  final String slashCommand;
  final String slashLabel;

  /// move_session: the chat is now in the target project under [sessionId].
  final bool moved;

  /// move_session: the harness kept the original chat in the source project.
  final bool sourceRetained;

  /// create_project: the project created on the PC.
  final ProjectInfo? project;

  /// Extra human-readable detail from the harness (e.g. why a folder was
  /// rejected) for errors that have no fixed code message.
  final String detail;

  bool get freeFormRequired => !ok && error == 'free_form_required';

  factory ControlResult.fromJson(Map<String, dynamic> j) => ControlResult(
        ok: _asBool(j['ok']),
        error: _asStringOrNull(j['error']),
        action: _asString(j['action']),
        queued: _asBool(j['queued']),
        cleared: _asBool(j['cleared']),
        choice: _asString(j['choice']),
        choices: ((j['choices'] as List?) ?? const []).map((e) => e.toString()).toList(),
        sessionId: _asString(j['sessionId']),
        model: _asString(j['model']),
        reasoning: _asString(j['reasoning']),
        verified: _asBool(j['verified']),
        active: _asString(j['active']),
        sentNow: _asBool(j['sentNow']),
        removed: _asBool(j['removed']),
        warning: _asString(j['warning']),
        shellMode: _asString(j['shellMode']),
        ui: _asString(j['ui']),
        slashCommand: _asString(j['slashCommand']),
        slashLabel: _asString(j['label']),
        moved: _asBool(j['moved']),
        sourceRetained: _asBool(j['sourceRetained']),
        project: j['project'] is Map ? ProjectInfo.fromJson(Map<String, dynamic>.from(j['project'] as Map)) : null,
        detail: _asString(j['detail']),
        network: _asBool(j['network']),
      );
}

/// A built-in slash command of the harness (Bionic's "/" menu).
class SlashCommand {
  const SlashCommand({
    required this.id,
    required this.keyword,
    required this.label,
    this.description = '',
    this.mode = 'direct',
    this.args = '',
    this.aliases = const [],
  });

  final String id;

  /// What the user types, e.g. "/compact".
  final String keyword;
  final String label;
  final String description;

  /// direct | dialog | card | template
  final String mode;

  /// Hint for the argument (e.g. "new name" for Rename Session).
  final String args;
  final List<String> aliases;

  /// Takes text after the keyword (Rename Session: "/rename My chat").
  bool get takesArgs => mode == 'dialog' && args.isNotEmpty;

  /// Opens a wizard card or a template chip in Bionic on the PC.
  bool get needsDesktop => mode == 'card' || mode == 'template';

  factory SlashCommand.fromJson(Map<String, dynamic> j) => SlashCommand(
        id: _asString(j['id']),
        keyword: _asString(j['keyword']),
        label: _asString(j['label']),
        description: _asString(j['description']),
        mode: _asString(j['mode'], 'direct').isEmpty ? 'direct' : _asString(j['mode'], 'direct'),
        args: _asString(j['args']),
        aliases: ((j['aliases'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

/// Result of `GET /api/control/slash-commands`.
class SlashCommandsResult {
  const SlashCommandsResult({
    required this.ok,
    this.supported = true,
    this.source = '',
    this.commands = const [],
    this.error,
  });

  final bool ok;
  final bool supported;
  final String source; // ui | static
  final List<SlashCommand> commands;
  final String? error;

  static const unsupported = SlashCommandsResult(ok: true, supported: false);

  factory SlashCommandsResult.fromJson(Map<String, dynamic> j) => SlashCommandsResult(
        ok: _asBool(j['ok']),
        supported: j['supported'] != false,
        source: _asString(j['source']),
        error: _asStringOrNull(j['error']),
        commands: ((j['commands'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => SlashCommand.fromJson(Map<String, dynamic>.from(e)))
            .where((c) => c.id.isNotEmpty && c.label.isNotEmpty)
            .toList(),
      );
}

/// A file waiting to be attached to the next message.
///
/// Either a file in the **user storage** (uploaded from the phone, has an
/// [id]) or a file in the **host storage** (on the PC's disk, has a
/// [hostPath] and no id).
class UploadedFile {
  const UploadedFile({
    required this.id,
    required this.name,
    required this.size,
    required this.mime,
    this.hostPath,
    this.createdAt = 0,
  });

  final String id;
  final String name;
  final int size;
  final String mime;

  /// Absolute path on the PC for files attached from the host's storage.
  /// Null for files uploaded from the phone (user storage).
  final String? hostPath;
  final int createdAt;

  bool get isHost => hostPath != null && hostPath!.isNotEmpty;

  /// Identity inside the pending-attachments list (host files have no id).
  String get key => isHost ? 'host:$hostPath' : 'id:$id';

  /// Entry for the `attachments` array of `POST /api/control/prompt`.
  Map<String, dynamic> toPromptJson() => isHost
      ? {'hostPath': hostPath, 'name': name}
      : {'id': id, 'name': name};

  factory UploadedFile.fromJson(Map<String, dynamic> j) => UploadedFile(
        id: _asString(j['id']),
        name: _asString(j['name'], 'file'),
        size: _asInt(j['size']),
        mime: _asString(j['mime'], 'application/octet-stream'),
        createdAt: _asInt(j['createdAt']),
      );

  /// A file from the PC's own storage (host storage), attached by path.
  factory UploadedFile.host({
    required String path,
    required String name,
    required int size,
    required String mime,
  }) =>
      UploadedFile(
        id: '',
        name: name.isEmpty ? path : name,
        size: size,
        mime: mime.isEmpty ? 'application/octet-stream' : mime,
        hostPath: path,
      );
}

/// One folder or file in the PC's host storage.
class HostEntry {
  const HostEntry({
    required this.name,
    required this.path,
    this.isDir = false,
    this.isRoot = false,
    this.size = 0,
    this.mime = '',
  });

  final String name;
  final String path;
  final bool isDir;

  /// True for the quick-access roots returned with a listing.
  final bool isRoot;
  final int size;
  final String mime;

  bool get isImage => mime.startsWith('image/');

  factory HostEntry.fromJson(Map<String, dynamic> j) {
    final kind = _asString(j['kind']);
    return HostEntry(
      name: _asString(j['name']),
      path: _asString(j['path']),
      isDir: kind == 'dir' || kind == 'root',
      isRoot: kind == 'root',
      size: _asInt(j['size']),
      mime: _asString(j['mime'], 'application/octet-stream'),
    );
  }
}

/// One folder of the PC's host storage: `GET /api/host-files?path=`.
class HostListing {
  const HostListing({
    required this.ok,
    this.path = '',
    this.parent,
    this.roots = const [],
    this.entries = const [],
    this.truncated = false,
    this.error,
    this.message,
  });

  final bool ok;
  final String path;
  final String? parent;
  final List<HostEntry> roots;
  final List<HostEntry> entries;
  final bool truncated;
  final String? error;
  final String? message;

  factory HostListing.fromJson(Map<String, dynamic> j) {
    List<HostEntry> list(String key) => ((j[key] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => HostEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return HostListing(
      ok: j['ok'] == true,
      path: _asString(j['path']),
      parent: _asStringOrNull(j['parent']),
      roots: list('roots'),
      entries: list('entries'),
      truncated: _asBool(j['truncated']),
      error: _asStringOrNull(j['error']),
      message: _asStringOrNull(j['message']),
    );
  }
}

/// Preview of one file on the PC (`GET /api/host-files/read`): the first
/// 128 KB of a text file, or just kind/size/mime for images and binaries.
class HostFilePreview {
  const HostFilePreview({
    required this.kind,
    required this.name,
    required this.path,
    required this.size,
    required this.mime,
    this.text = '',
    this.truncated = false,
  });

  /// `text`, `image` or `binary`.
  final String kind;
  final String name;
  final String path;
  final int size;
  final String mime;
  final String text;
  final bool truncated;

  factory HostFilePreview.fromJson(Map<String, dynamic> j) => HostFilePreview(
        kind: _asString(j['kind'], 'binary'),
        name: _asString(j['name']),
        path: _asString(j['path']),
        size: _asInt(j['size']),
        mime: _asString(j['mime']),
        text: _asString(j['text']),
        truncated: _asBool(j['truncated']),
      );
}

/// One usage-limit window (weekly or 5-hour) of the harness account.
class UsageWindow {
  const UsageWindow({
    this.limitMicrocredits = '',
    this.remainingMicrocredits = '',
    this.remainingBasisPoints = 0,
    this.resetsAtIso,
    this.canFundNextRequest = true,
  });

  final String limitMicrocredits;
  final String remainingMicrocredits;

  /// 0..10000 — 10000 means 100% remaining.
  final int remainingBasisPoints;
  final String? resetsAtIso;
  final bool canFundNextRequest;

  /// 0.0..100.0
  double get percentRemaining => remainingBasisPoints / 100.0;
  bool get isEmpty => remainingBasisPoints <= 0;

  factory UsageWindow.fromJson(Map<String, dynamic> j) {
    final bp = _asInt(j['remainingBasisPoints']);
    return UsageWindow(
      limitMicrocredits: _asString(j['limitMicrocredits']),
      remainingMicrocredits: _asString(j['remainingMicrocredits']),
      remainingBasisPoints: bp < 0 ? 0 : (bp > 10000 ? 10000 : bp),
      resetsAtIso: _asStringOrNull(j['resetsAtIso']),
      canFundNextRequest: j['canFundNextRequest'] != false,
    );
  }
}

/// One entry of the account's usage limits: the base plan or a specific model.
class UsageLimit {
  const UsageLimit({this.category, this.modelIdentifier, this.modelLabel, this.weekly, this.fiveHour});

  final String? category;
  final String? modelIdentifier;
  final String? modelLabel;
  final UsageWindow? weekly;
  final UsageWindow? fiveHour;

  /// True when the limit is about one model rather than the whole account.
  bool get isModelSpecific => modelIdentifier != null && modelIdentifier!.isNotEmpty;
  String get modelName => (modelLabel != null && modelLabel!.isNotEmpty) ? modelLabel! : (modelIdentifier ?? '');

  factory UsageLimit.fromJson(Map<String, dynamic> j) => UsageLimit(
        category: _asStringOrNull(j['category']),
        modelIdentifier: _asStringOrNull(j['modelIdentifier']),
        modelLabel: _asStringOrNull(j['modelLabel']),
        weekly: j['weekly'] is Map ? UsageWindow.fromJson(Map<String, dynamic>.from(j['weekly'] as Map)) : null,
        fiveHour: j['fiveHour'] is Map ? UsageWindow.fromJson(Map<String, dynamic>.from(j['fiveHour'] as Map)) : null,
      );
}

/// The paid plan of the harness account.
class BillingPlan {
  const BillingPlan({required this.name, this.monthlyPriceMicrodollars});

  final String name;
  final String? monthlyPriceMicrodollars;

  /// "$20.00/month" label, or null when the price is unknown.
  String? get priceLabel {
    final micros = int.tryParse(monthlyPriceMicrodollars ?? '');
    if (micros == null) return null;
    return '\$${(micros / 1000000).toStringAsFixed(2)}/month';
  }

  factory BillingPlan.fromJson(Map<String, dynamic> j) => BillingPlan(
        name: _asString(j['name']),
        monthlyPriceMicrodollars: _asStringOrNull(j['monthlyPriceMicrodollars']),
      );
}

/// Plan and usage limits of the account: `GET /api/control/billing`.
class BillingInfo {
  const BillingInfo({
    this.ok = true,
    this.supported = true,
    this.available = false,
    this.generatedAtIso,
    this.accountType,
    this.organization,
    this.plan,
    this.limits = const [],
    this.error,
  });

  final bool ok;
  final bool supported;

  /// False when the harness has no cached billing data yet.
  final bool available;
  final String? generatedAtIso;

  /// `personal` or `organization`.
  final String? accountType;
  final String? organization;
  final BillingPlan? plan;
  final List<UsageLimit> limits;
  final String? error;

  DateTime? get generatedAt => generatedAtIso == null ? null : DateTime.tryParse(generatedAtIso!)?.toLocal();

  /// Limits that actually carry a window to show.
  List<UsageLimit> get visibleLimits => limits.where((l) => l.weekly != null || l.fiveHour != null).toList();

  static const BillingInfo unsupported = BillingInfo(ok: true, supported: false);

  factory BillingInfo.fromJson(Map<String, dynamic> j) => BillingInfo(
        ok: _asBool(j['ok']) || j['ok'] == null,
        supported: j['supported'] != false,
        available: _asBool(j['available']),
        generatedAtIso: _asStringOrNull(j['generatedAtIso']),
        accountType: j['account'] is Map ? _asStringOrNull((j['account'] as Map)['type']) : null,
        organization: j['account'] is Map ? _asStringOrNull((j['account'] as Map)['organization']) : null,
        plan: j['plan'] is Map ? BillingPlan.fromJson(Map<String, dynamic>.from(j['plan'] as Map)) : null,
        limits: ((j['limits'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => UsageLimit.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        error: _asStringOrNull(j['error']),
      );
}

/// One queued follow-up message (Bionic's send queue).
class QueueItem {
  const QueueItem({
    required this.id,
    required this.type,
    required this.text,
    this.createdAt = 0,
    this.scheduledForTimestamp,
    this.isSteering = false,
    this.attachments = 0,
  });

  final String id;
  final String type;
  final String text;
  final int createdAt;
  final int? scheduledForTimestamp;
  final bool isSteering;
  final int attachments;

  bool get isScheduled => (scheduledForTimestamp ?? 0) > 0;
  bool get hasAttachments => attachments > 0;

  factory QueueItem.fromJson(Map<String, dynamic> j) => QueueItem(
        id: _asString(j['id']),
        type: _asString(j['type'], 'userMessage'),
        text: _asString(j['text']),
        createdAt: _asInt(j['createdAt']),
        scheduledForTimestamp: _asIntOrNull(j['scheduledForTimestamp']),
        isSteering: _asBool(j['isSteering']),
        attachments: _asInt(j['attachments']),
      );
}

class QueuePayload {
  const QueuePayload({required this.ok, required this.supported, this.items = const [], this.error});

  final bool ok;
  final bool supported;
  final List<QueueItem> items;
  final String? error;

  static const unsupported = QueuePayload(ok: true, supported: false);

  factory QueuePayload.fromJson(Map<String, dynamic> j) => QueuePayload(
        ok: _asBool(j['ok']),
        supported: j['supported'] != false,
        error: _asStringOrNull(j['error']),
        items: ((j['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => QueueItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class BlocksPage {
  const BlocksPage({
    required this.unchanged,
    required this.session,
    required this.headEntryId,
    required this.totalEntries,
    required this.blocks,
    required this.nextOlder,
  });

  final bool unchanged;
  final SessionMeta? session;
  final String? headEntryId;
  final int totalEntries;
  final List<Map<String, dynamic>> blocks;
  final String? nextOlder;

  factory BlocksPage.fromJson(Map<String, dynamic> j) {
    final session = j['session'] is Map ? SessionMeta.fromJson(Map<String, dynamic>.from(j['session'] as Map)) : null;
    final blocks = ((j['blocks'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return BlocksPage(
      unchanged: _asBool(j['unchanged']),
      session: session,
      headEntryId: _asStringOrNull(j['headEntryId']),
      totalEntries: _asInt(j['totalEntries']),
      blocks: blocks,
      nextOlder: _asStringOrNull(j['nextOlder']),
    );
  }
}

/// Permission scopes understood by the bridge (`/api/auth/me`).
/// `userFiles` — upload from the phone to the user storage / attach those files;
/// `hostFiles` — browse the PC's folders (host storage) and attach files from there.
const List<String> kAllScopes = ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host'];

/// Who this app is talking as: a paired device with scopes, or the PC master token.
class AccessInfo {
  const AccessInfo({
    required this.scopes,
    this.deviceId,
    this.name = '',
    this.platform,
    this.isMaster = false,
    this.remembered = true,
    this.expiresAt,
  });

  final List<String> scopes;
  final String? deviceId;
  final String name;
  final String? platform;
  final bool isMaster;
  final bool remembered;
  final int? expiresAt;

  factory AccessInfo.full() => const AccessInfo(scopes: kAllScopes, isMaster: true, name: 'PC admin');

  factory AccessInfo.fromJson(Map<String, dynamic> j) => AccessInfo(
        scopes: ((j['scopes'] as List?) ?? const []).map((e) => e.toString()).toList(),
        deviceId: _asStringOrNull(j['deviceId']),
        name: _asString(j['name']),
        platform: _asStringOrNull(j['platform']),
        isMaster: _asBool(j['isMaster']),
        remembered: j['remembered'] == null ? true : _asBool(j['remembered']),
        expiresAt: j['expiresAt'] is int ? j['expiresAt'] as int : null,
      );
}

/// Result of `GET /api/search?q=`.
class SearchResult {
  const SearchResult({
    required this.projectId,
    required this.sessionId,
    required this.title,
    this.projectName = '',
    this.snippet = '',
    this.ts = 0,
  });

  final String projectId;
  final String sessionId;
  final String title;
  final String projectName;
  final String snippet;
  final int ts;

  factory SearchResult.fromJson(Map<String, dynamic> j) => SearchResult(
        projectId: _asString(j['projectId']),
        sessionId: _asString(j['sessionId']),
        title: _asString(j['title'], 'New chat'),
        projectName: _asString(j['projectName']),
        snippet: _asString(j['snippet']),
        ts: _asInt(j['ts']),
      );
}

class SearchResponse {
  const SearchResponse({required this.ok, this.supported = true, this.source = '', this.results = const [], this.error});

  final bool ok;
  final bool supported;
  final String source;
  final List<SearchResult> results;
  final String? error;

  factory SearchResponse.fromJson(Map<String, dynamic> j) => SearchResponse(
        ok: _asBool(j['ok']),
        supported: j['supported'] != false,
        source: _asString(j['source']),
        error: _asStringOrNull(j['error']),
        results: ((j['results'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => SearchResult.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

/// One delayed send stored on the gateway (`GET /api/control/scheduled`).
class ScheduledMessage {
  const ScheduledMessage({
    required this.id,
    required this.projectId,
    required this.sessionId,
    required this.text,
    required this.sendAt,
    this.attachments = 0,
    this.createdAt = 0,
    this.overdue = false,
    this.lastError = '',
  });

  final String id;
  final String projectId;
  final String sessionId;
  final String text;
  final int sendAt;
  final int attachments;
  final int createdAt;
  final bool overdue;
  final String lastError;

  DateTime get sendAtTime => DateTime.fromMillisecondsSinceEpoch(sendAt);

  factory ScheduledMessage.fromJson(Map<String, dynamic> j) => ScheduledMessage(
        id: _asString(j['id']),
        projectId: _asString(j['projectId']),
        sessionId: _asString(j['sessionId']),
        text: _asString(j['text']),
        sendAt: _asInt(j['sendAt']),
        attachments: _asInt(j['attachments']),
        createdAt: _asInt(j['createdAt']),
        overdue: _asBool(j['overdue']),
        lastError: _asString(j['lastError']),
      );
}

/// Result of `POST /api/control/schedule`.
class ScheduleResult {
  const ScheduleResult({required this.ok, this.id = '', this.sendAt = 0, this.error});

  final bool ok;
  final String id;
  final int sendAt;
  final String? error;

  factory ScheduleResult.fromJson(Map<String, dynamic> j) => ScheduleResult(
        ok: _asBool(j['ok']),
        id: _asString(j['id']),
        sendAt: _asInt(j['sendAt']),
        error: _asStringOrNull(j['error']),
      );
}

/// Result of `GET /api/auth/info` (public).
class AuthInfo {
  const AuthInfo({
    required this.hostname,
    this.hostId = '',
    this.version = '',
    this.passwordSet = false,
  });

  final String hostname;

  /// Stable non-secret id of the PC; the same across its Tailscale and Wi-Fi addresses.
  final String hostId;
  final String version;
  final bool passwordSet;

  factory AuthInfo.fromJson(Map<String, dynamic> j) => AuthInfo(
        hostname: _asString(j['hostname']),
        hostId: _asString(j['hostId']),
        version: _asString(j['version']),
        passwordSet: _asBool(j['passwordSet']),
      );
}

/// Result of `POST /api/auth/request`: a pending pairing request on the PC.
class AccessRequestInfo {
  const AccessRequestInfo({required this.requestId, required this.pollToken, required this.expiresAt});

  final String requestId;
  final String pollToken;
  final int expiresAt;
}

/// Result of `POST /api/auth/poll`.
class AccessPollResult {
  const AccessPollResult({
    required this.status,
    this.token,
    this.scopes = const [],
    this.deviceId,
    this.remembered = false,
  });

  final String status; // pending | approved | denied | expired | unknown
  final String? token;
  final List<String> scopes;
  final String? deviceId;
  final bool remembered;

  factory AccessPollResult.fromJson(Map<String, dynamic> j) => AccessPollResult(
        status: _asString(j['status']).isEmpty ? 'unknown' : _asString(j['status']),
        token: _asStringOrNull(j['token']),
        scopes: ((j['scopes'] as List?) ?? const []).map((e) => e.toString()).toList(),
        deviceId: _asStringOrNull(j['deviceId']),
        remembered: _asBool(j['remembered']),
      );
}
