import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'events.dart';
import 'models.dart';
import 'tls_pins.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.statusCode, this.code]);

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => message;
}

/// Result of a chat export: the document text and the suggested file name.
class ExportedChat {
  const ExportedChat({required this.text, required this.fileName, required this.format});

  final String text;
  final String fileName;
  final String format;
}

class _RawResponse {
  const _RawResponse(this.statusCode, this.json, this.code);
  final int statusCode;
  final Map<String, dynamic> json;
  final String? code;
}

const int kDefaultBridgePort = 8787;

/// Turns what the user typed into a bridge base URL.
/// Accepts `100.64.0.10:8787`, `100.64.0.10` (port 8787 by default),
/// `my-pc:8787`, `http://host:8787`, `https://host`.
String normalizeBridgeAddress(String raw) {
  var u = raw.trim();
  if (u.isEmpty) return '';
  if (!u.contains('://')) u = 'http://$u';
  Uri? p;
  try {
    p = Uri.parse(u);
  } catch (_) {
    p = null;
  }
  if (p == null || p.host.isEmpty) return u.replaceAll(RegExp(r'/+$'), '');
  final scheme = (p.scheme == 'https' || p.scheme == 'http') ? p.scheme : 'http';
  final host = p.host.contains(':') ? '[${p.host}]' : p.host;
  final port = p.hasPort ? p.port : kDefaultBridgePort;
  var path = p.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  return '$scheme://$host:$port$path';
}

/// Short form for the address field: no `http://`, no trailing slash.
/// `http://100.64.0.10:8787` -> `100.64.0.10:8787`.
String prettyBridgeAddress(String raw) {
  var u = raw.trim();
  if (u.startsWith('http://')) u = u.substring(7);
  while (u.endsWith('/')) {
    u = u.substring(0, u.length - 1);
  }
  return u;
}

/// Thin HTTP client for the PocketHarness gateway.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required String token,
    List<String>? scopes,
    this.isMaster = false,
    http.Client? httpClient,
    this.sseClientFactory,
  })  : baseUrl = normalizeBridgeAddress(baseUrl),
        token = token.trim(),
        _scopes = {...(scopes ?? kAllScopes)},
        _http = httpClient ?? createTrustedHttpClient();

  final String baseUrl;

  /// Bearer token of the current session. Updated when the device signs in
  /// again after the PC stopped remote control (Reconnect).
  String token;
  final http.Client _http;

  bool _closed = false;

  /// True after [close]: the session is over and in-flight requests fail with
  /// a "connection closed" [ApiException] (code `client_closed`) that screens
  /// must ignore instead of showing it to the user.
  bool get isClosed => _closed;

  /// Optional factory for the SSE transport (tests inject a fake stream).
  final http.Client Function()? sseClientFactory;

  /// Underlying HTTP transport, reused by the reconnect sign-in.
  http.Client get httpClient => _http;

  Set<String> _scopes;
  Set<String> _harnessCaps = {};
  GatewayEvents? _events;

  /// Shared live events connection (SSE). Created on first use.
  GatewayEvents get events => _events ??= GatewayEvents(this, sseClientFactory: sseClientFactory);

  /// True when connected with the PC master token (full access, no scopes).
  bool isMaster;

  /// Harness adapter behind the gateway (from `/api/health`).
  String harnessId = '';
  String harnessName = '';
  String harnessHint = '';

  List<String> get scopes => kAllScopes.where(_scopes.contains).toList();

  /// Whether this device may use the given bridge permission scope.
  bool can(String scope) => isMaster || _scopes.contains(scope);

  /// Whether the connected harness adapter supports a capability
  /// (send, models, interrupt, approvals, newChat, open, files, eval).
  /// Older gateways do not report capabilities -> assume everything is supported.
  bool harnessCan(String capability) => _harnessCaps.isEmpty || _harnessCaps.contains(capability);

  String get harnessLabel => harnessName.isNotEmpty ? harnessName : (harnessId.isNotEmpty ? harnessId : 'the harness');

  void applyAccess(AccessInfo info) {
    _scopes = info.scopes.toSet();
    isMaster = info.isMaster;
  }

  void applyHealth(HealthInfo h) {
    harnessId = h.harnessId;
    harnessName = h.harnessName;
    harnessHint = h.harnessHint;
    _harnessCaps = h.capabilities;
  }

  static String normalizeBaseUrl(String raw) => normalizeBridgeAddress(raw);

  Map<String, String> get authHeaders => {'Authorization': 'Bearer $token'};

  Uri absolute(String path) => Uri.parse('$baseUrl$path');

  /// Absolute URL for file links. The bridge reports image/file URLs as
  /// paths (`/api/projects/:pid/files/:key`), while `Image.network` needs a
  /// full URL — resolve them against [baseUrl].
  String resolveUrl(String url) {
    final u = url.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    if (u.startsWith('/')) return '$baseUrl$u';
    return '$baseUrl/$u';
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: query);
  }

  static String? _errorCode(Map<String, dynamic>? j) {
    final err = j?['error'];
    if (err is Map) return err['code']?.toString();
    return null;
  }

  static String _errorMessage(Map<String, dynamic>? j) {
    final err = j?['error'];
    if (err is Map) return '${err['message'] ?? ''}';
    if (err is String) return err;
    return '';
  }

  ApiException _closedError() => ApiException('Connection closed', 0, 'client_closed');

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (_closed) throw _closedError();
    http.Response res;
    try {
      res = await _http.get(_uri(path, query), headers: authHeaders).timeout(timeout);
    } on TimeoutException {
      throw ApiException('Server did not respond');
    } on SocketException catch (e) {
      throw ApiException('Cannot reach bridge (${e.message})');
    } on HandshakeException {
      throw ApiException('TLS handshake failed');
    } on HttpException catch (e) {
      throw ApiException('HTTP error: ${e.message}');
    } on http.ClientException catch (e) {
      if (_closed) throw _closedError();
      throw ApiException('HTTP request failed: ${e.message}');
    }
    Map<String, dynamic>? j;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) j = decoded;
    } catch (_) {}
    if (res.statusCode == 401) {
      throw ApiException('Access denied: remote control was stopped on the PC or the token is invalid', 401, _errorCode(j));
    }
    if (res.statusCode == 403) {
      final msg = _errorMessage(j);
      throw ApiException(msg.isNotEmpty ? msg : 'Not enough permissions for this action', 403, _errorCode(j));
    }
    if (res.statusCode != 200) {
      final msg = _errorMessage(j);
      throw ApiException(msg.isNotEmpty ? msg : 'Bridge error ${res.statusCode}', res.statusCode, _errorCode(j));
    }
    if (j == null) throw ApiException('Unexpected response from bridge');
    return j;
  }

  /// GET that expects raw bytes (file downloads). Errors come back as JSON
  /// and are mapped exactly like in [_get].
  Future<http.Response> _getBytes(
    String path, {
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    if (_closed) throw _closedError();
    http.Response res;
    try {
      res = await _http.get(_uri(path, query), headers: authHeaders).timeout(timeout);
    } on TimeoutException {
      throw ApiException('Server did not respond');
    } on SocketException catch (e) {
      throw ApiException('Cannot reach bridge (${e.message})');
    } on HandshakeException {
      throw ApiException('TLS handshake failed');
    } on HttpException catch (e) {
      throw ApiException('HTTP error: ${e.message}');
    } on http.ClientException catch (e) {
      if (_closed) throw _closedError();
      throw ApiException('HTTP request failed: ${e.message}');
    }
    if (res.statusCode == 200) return res;
    Map<String, dynamic>? j;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) j = decoded;
    } catch (_) {}
    if (res.statusCode == 401) {
      throw ApiException('Access denied: remote control was stopped on the PC or the token is invalid', 401, _errorCode(j));
    }
    if (res.statusCode == 403) {
      final msg = _errorMessage(j);
      throw ApiException(msg.isNotEmpty ? msg : 'Not enough permissions for this action', 403, _errorCode(j));
    }
    final msg = _errorMessage(j);
    throw ApiException(msg.isNotEmpty ? msg : 'Bridge error ${res.statusCode}', res.statusCode, _errorCode(j));
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 45),
  }) async {
    if (_closed) throw _closedError();
    http.Response res;
    try {
      res = await _http
          .post(
            _uri(path),
            headers: {...authHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode(body ?? const <String, dynamic>{}),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw ApiException('Server did not respond');
    } on SocketException catch (e) {
      throw ApiException('Cannot reach bridge (${e.message})');
    } on HttpException catch (e) {
      throw ApiException('HTTP error: ${e.message}');
    } on http.ClientException catch (e) {
      if (_closed) throw _closedError();
      throw ApiException('HTTP request failed: ${e.message}');
    }
    Map<String, dynamic>? j;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) j = decoded;
    } catch (_) {}
    if (res.statusCode == 401) {
      throw ApiException('Access denied: remote control was stopped on the PC or the token is invalid', 401, _errorCode(j));
    }
    if (res.statusCode >= 400) {
      if (j != null && j['ok'] == false) return j; // 502 from a control action
      final msg = _errorMessage(j);
      throw ApiException(msg.isNotEmpty ? msg : 'Bridge error ${res.statusCode}', res.statusCode, _errorCode(j));
    }
    return j ?? <String, dynamic>{'ok': false, 'error': 'bad_response'};
  }

  // ---- Access / permissions -------------------------------------------------

  /// `GET /api/auth/me` — device name, permission scopes, master-token flag.
  Future<AccessInfo> authMe() async {
    final j = await _get('/api/auth/me', timeout: const Duration(seconds: 8));
    return AccessInfo.fromJson(j);
  }

  static Future<_RawResponse> _publicPost(String url, Map<String, dynamic> body, {http.Client? client}) async {
    final transport = client ?? createTrustedHttpClient();
    try {
      final res = await transport
          .post(Uri.parse(url), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));
      Map<String, dynamic> j = {};
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) j = decoded;
      } catch (_) {}
      return _RawResponse(res.statusCode, j, _errorCode(j));
    } on TimeoutException {
      throw ApiException('Server did not respond');
    } on SocketException catch (e) {
      throw ApiException('Cannot reach bridge (${e.message})');
    } on HandshakeException {
      throw ApiException('TLS handshake failed');
    } on HttpException catch (e) {
      throw ApiException('HTTP error: ${e.message}');
    } finally {
      if (client == null) transport.close();
    }
  }

  /// `GET /api/auth/info` — public gateway info, including the stable
  /// [AuthInfo.hostId] that identifies the PC behind both its Tailscale and
  /// Wi-Fi addresses.
  static Future<AuthInfo?> authInfo({
    required String baseUrl,
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final transport = httpClient ?? createTrustedHttpClient();
    try {
      final res = await transport
          .get(Uri.parse('${normalizeBaseUrl(baseUrl)}/api/auth/info'))
          .timeout(timeout);
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map) return AuthInfo.fromJson(Map<String, dynamic>.from(decoded));
      return null;
    } catch (_) {
      return null;
    } finally {
      if (httpClient == null) transport.close();
    }
  }

  /// `POST /api/auth/login` — silent sign-in tried before asking for a password.
  /// The phone sends its client id and the device key it was given when the PC
  /// remembered it. Returns status `approved` (with token/scopes/deviceId) for
  /// a remembered (or still-alive session) device, or `password_required` —
  /// then the app asks for the remote-control password.
  static Future<AccessPollResult> login({
    required String baseUrl,
    required String clientId,
    String? token,
    http.Client? httpClient,
  }) async {
    final url = '${normalizeBaseUrl(baseUrl)}/api/auth/login';
    final res = await _publicPost(url, {
      'clientId': clientId,
      if (token != null && token.isNotEmpty) 'token': token,
    }, client: httpClient);
    if (res.statusCode == 200 && res.json['ok'] == true) {
      return AccessPollResult.fromJson(res.json);
    }
    final message = _errorMessage(res.json);
    throw ApiException(message.isNotEmpty ? message : 'Could not reach the PC (${res.statusCode})', res.statusCode, res.code);
  }

  /// Ask the PC for access using the remote-control password set on the PC
  /// or, when [pairCode] is given (scanned from the PC's pairing QR code),
  /// the one-time pairing code instead of the password.
  /// The PC user approves or denies the request in the admin page.
  static Future<AccessRequestInfo> requestAccess({
    required String baseUrl,
    String password = '',
    String? pairCode,
    required String deviceName,
    required String platform,
    required String clientId,
    String? want,
  }) async {
    final url = '${normalizeBaseUrl(baseUrl)}/api/auth/request';
    final pair = pairCode?.trim() ?? '';
    final res = await _publicPost(url, {
      if (pair.isNotEmpty) 'pairCode': pair else 'password': password,
      'deviceName': deviceName,
      'platform': platform,
      'clientId': clientId,
      if (want != null && want.isNotEmpty) 'want': want,
    });
    if (res.statusCode == 200 && res.json['ok'] == true) {
      return AccessRequestInfo(
        requestId: '${res.json['requestId'] ?? ''}',
        pollToken: '${res.json['pollToken'] ?? ''}',
        expiresAt: res.json['expiresAt'] is int ? res.json['expiresAt'] as int : 0,
      );
    }
    final code = res.code;
    final message = switch (code) {
      'password_not_set' =>
        'No remote-control password is set on the PC yet. On the PC open http://127.0.0.1:8787/admin '
            '(or run: node bridge/bridge.mjs --set-password).',
      'bad_password' => 'Wrong password',
      'bad_pair_code' => 'The pairing code is wrong or expired. Show a fresh QR code on the PC.',
      'too_many_attempts' => 'Too many wrong attempts. Try again in a few minutes.',
      _ => _errorMessage(res.json).isNotEmpty ? _errorMessage(res.json) : 'Could not request access (${res.statusCode})',
    };
    throw ApiException(message, res.statusCode, code);
  }

  /// Poll a pending access request. Returns status: pending / approved / denied / expired / unknown.
  static Future<AccessPollResult> pollAccess({
    required String baseUrl,
    required String requestId,
    required String pollToken,
  }) async {
    final url = '${normalizeBaseUrl(baseUrl)}/api/auth/poll';
    final res = await _publicPost(url, {'requestId': requestId, 'pollToken': pollToken});
    if (res.statusCode != 200) {
      throw ApiException('Bridge error ${res.statusCode}', res.statusCode, res.code);
    }
    return AccessPollResult.fromJson(res.json);
  }

  /// `POST /api/auth/disconnect` — tell the PC this device is going offline
  /// (plain "Disconnect": the device stays remembered). The PC stops showing
  /// the "Remote control active" overlay right away. Best-effort: older
  /// gateways answer 404.
  Future<void> disconnectSelf() async {
    await _post('/api/auth/disconnect', body: const <String, dynamic>{});
  }

  /// `POST /api/auth/revoke-self` — revoke this device on the PC
  /// ("Disconnect & revoke access"). Its key stops working immediately.
  Future<void> revokeSelf() async {
    final j = await _post('/api/auth/revoke-self', body: const <String, dynamic>{});
    if (j['ok'] != true) {
      throw ApiException('Could not revoke access on the PC');
    }
  }

  // ---- Control --------------------------------------------------------------

  Future<ControlStatus> controlStatus() async {
    final j = await _get('/api/control/status', timeout: const Duration(seconds: 10));
    return ControlStatus.fromJson(j);
  }

  Future<ModelsResult> controlModels({String? projectId, String? sessionId}) async {
    final query = <String, String>{
      if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
      if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
    };
    final j = await _get('/api/control/models', query: query, timeout: const Duration(seconds: 25));
    return ModelsResult.fromJson(j);
  }

  /// `GET /api/control/slash-commands` — built-in slash commands of the
  /// harness (Bionic: read live from the "/" suggestions menu).
  Future<SlashCommandsResult> slashCommands({String? projectId, String? sessionId}) async {
    final query = <String, String>{
      if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
      if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
    };
    try {
      final j = await _get('/api/control/slash-commands', query: query, timeout: const Duration(seconds: 15));
      return SlashCommandsResult.fromJson(j);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return SlashCommandsResult.unsupported;
      rethrow;
    }
  }

  /// `GET /api/control/billing` — plan and usage limits of the harness
  /// account (Bionic: the Billing tab of the settings).
  ///
  /// [fresh] asks the gateway to refresh a stale harness cache right now
  /// (Bionic: the gateway briefly opens the Billing tab for it).
  Future<BillingInfo> billing({bool fresh = false}) async {
    try {
      final j = await _get(
        '/api/control/billing',
        query: fresh ? const {'fresh': '1'} : null,
        timeout: const Duration(seconds: 25),
      );
      return BillingInfo.fromJson(j);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return BillingInfo.unsupported;
      rethrow;
    }
  }

  /// POST `/api/control/<action>` — prompt, interrupt, model, reasoning,
  /// answer, new_chat, open, slash_command. Operation failures come back as ok=false.
  Future<ControlResult> controlPost(String action, Map<String, dynamic> body) async {
    try {
      final j = await _post('/api/control/$action', body: body);
      return ControlResult.fromJson(j);
    } on ApiException catch (e) {
      // statusCode == null (or 0 for a closed client): the request never got
      // an HTTP answer from the PC — the offline outbox keeps such messages.
      final offline = e.statusCode == null || e.statusCode == 0;
      return ControlResult(ok: false, error: e.message, network: offline);
    }
  }

  /// POST `/api/control/move_session` — moves a chat to another project on the
  /// PC. The harness copies the chat under a new session id ([ControlResult.sessionId]).
  Future<ControlResult> moveSession({
    required String projectId,
    required String sessionId,
    required String targetProjectId,
  }) =>
      controlPost('move_session', {
        'projectId': projectId,
        'sessionId': sessionId,
        'targetProjectId': targetProjectId,
      });

  /// POST `/api/control/create_project` — creates a new project on the PC.
  Future<ControlResult> createProject({required String name, String workingDirectory = ''}) =>
      controlPost('create_project', {
        'name': name.trim(),
        if (workingDirectory.trim().isNotEmpty) 'workingDirectory': workingDirectory.trim(),
      });

  Future<HealthInfo> health() async {
    final h = HealthInfo.fromJson(await _get('/api/health', timeout: const Duration(seconds: 8)));
    applyHealth(h);
    return h;
  }

  Future<List<ProjectInfo>> projects() async {
    final j = await _get('/api/projects');
    final list = ((j['projects'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => ProjectInfo.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return list;
  }

  Future<SessionsPayload> sessions(String projectId, {bool includeTransient = true}) async {
    final j = await _get(
      '/api/projects/$projectId/sessions',
      query: {'includeTransient': includeTransient ? '1' : '0'},
    );
    return SessionsPayload.fromJson(j);
  }

  Future<BlocksPage> blocks(
    String projectId,
    String sessionId, {
    String? before,
    int limit = 60,
    String? head,
  }) async {
    final q = <String, String>{'limit': '$limit'};
    if (before != null) q['before'] = before;
    if (head != null) q['head'] = head;
    final j = await _get('/api/projects/$projectId/sessions/$sessionId/blocks', query: q);
    return BlocksPage.fromJson(j);
  }

  /// `GET /api/projects/:pid/sessions/:sid/queue` — queued follow-up turns.
  /// Older gateways do not have this route (404) -> reported as unsupported.
  Future<QueuePayload> queue(String projectId, String sessionId) async {
    try {
      final j = await _get(
        '/api/projects/$projectId/sessions/$sessionId/queue',
        timeout: const Duration(seconds: 15),
      );
      return QueuePayload.fromJson(j);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return QueuePayload.unsupported;
      rethrow;
    }
  }

  /// `GET /api/search?q=` — full-text search across chats. Older gateways
  /// answer 404 -> reported as unsupported.
  Future<SearchResponse> search(String query, {int limit = 40}) async {
    final q = query.trim();
    if (q.length < 2) return const SearchResponse(ok: true, results: []);
    try {
      final j = await _get('/api/search', query: {'q': q, 'limit': '$limit'}, timeout: const Duration(seconds: 25));
      return SearchResponse.fromJson(j);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const SearchResponse(ok: true, supported: false);
      rethrow;
    }
  }

  /// `GET /api/control/scheduled` — delayed sends of this chat stored on the PC.
  Future<List<ScheduledMessage>> scheduledMessages({required String projectId, required String sessionId}) async {
    try {
      final j = await _get(
        '/api/control/scheduled',
        query: {'projectId': projectId, 'sessionId': sessionId},
        timeout: const Duration(seconds: 12),
      );
      return ((j['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => ScheduledMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  /// `POST /api/control/schedule` — send [text] (and attachments) later; the
  /// delayed job lives on the PC and runs even when the phone is offline.
  Future<ScheduleResult> schedulePrompt({
    required String projectId,
    required String sessionId,
    required String text,
    required int sendAt,
    List<UploadedFile> attachments = const [],
  }) async {
    try {
      final j = await _post('/api/control/schedule', body: {
        'projectId': projectId,
        'sessionId': sessionId,
        'text': text,
        'sendAt': sendAt,
        if (attachments.isNotEmpty) 'attachments': [for (final f in attachments) f.toPromptJson()],
      });
      return ScheduleResult.fromJson(j);
    } on ApiException catch (e) {
      return ScheduleResult(ok: false, error: e.message);
    }
  }

  /// `POST /api/control/schedule_cancel` — cancels a delayed send.
  Future<bool> cancelScheduled(String id) async {
    try {
      final j = await _post('/api/control/schedule_cancel', body: {'id': id});
      return j['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  /// `GET /api/user-files` — files kept in the user's storage on the PC
  /// (uploaded from the phone, waiting to be attached to tasks).
  Future<List<UploadedFile>> userFiles() async {
    final j = await _get('/api/user-files', timeout: const Duration(seconds: 15));
    return ((j['files'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => UploadedFile.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// `POST /api/user-files/remove` — deletes a file from the user's storage.
  Future<void> removeUserFile(String id) async {
    try {
      await _post('/api/user-files/remove', body: {'id': id});
    } on ApiException catch (e) {
      if (e.statusCode == 404) return; // already gone
      rethrow;
    }
  }

  /// `GET /api/host-files?path=` — lists a folder of the PC's own storage
  /// (host storage). Without [path] the PC's home folder is listed.
  Future<HostListing> hostFiles({String? path}) async {
    final j = await _get(
      '/api/host-files',
      query: {if (path != null && path.isNotEmpty) 'path': path},
      timeout: const Duration(seconds: 20),
    );
    return HostListing.fromJson(j);
  }

  /// `GET /api/host-files/read?path=&base=` — preview of one file on the PC
  /// for the in-app file tab: the first 128 KB of a text file, or just its
  /// kind/size/mime for images and binary files. Needs the `hostFiles` scope.
  Future<HostFilePreview> readHostFile(String path, {String? base}) async {
    final j = await _get(
      '/api/host-files/read',
      query: {
        'path': path,
        if (base != null && base.isNotEmpty) 'base': base,
      },
      timeout: const Duration(seconds: 20),
    );
    return HostFilePreview.fromJson(j);
  }

  /// Bytes of one file on the PC (`GET /api/host-files/raw`), used for images
  /// in the file tab. Needs the `hostFiles` scope.
  Future<Uint8List> hostFileBytes(String path, {String? base}) async {
    final res = await _getBytes('/api/host-files/raw', query: {
      'path': path,
      if (base != null && base.isNotEmpty) 'base': base,
    });
    return res.bodyBytes;
  }

  /// Bytes and content type of a file the gateway itself serves
  /// (`/api/projects/:pid/files/:key`).
  Future<({Uint8List bytes, String mime})> gatewayFile(String path) async {
    final res = await _getBytes(path, timeout: const Duration(seconds: 45));
    final ct = (res.headers['content-type'] ?? '').split(';').first.trim().toLowerCase();
    return (bytes: res.bodyBytes, mime: ct);
  }

  /// `GET /api/projects/:pid/sessions/:sid/export?format=md|json` — the whole
  /// chat rendered by the gateway (Markdown for reading, JSON for backup).
  /// Needs the `view` scope.
  Future<ExportedChat> exportSession(String projectId, String sessionId, {String format = 'md'}) async {
    final fmt = format == 'json' ? 'json' : 'md';
    final res = await _getBytes(
      '/api/projects/$projectId/sessions/$sessionId/export',
      query: {'format': fmt},
      timeout: const Duration(seconds: 90),
    );
    final cd = res.headers['content-disposition'] ?? '';
    final m = RegExp(r'filename="?([^";]+)"?').firstMatch(cd);
    final name = (m?.group(1) ?? '').trim();
    final short = sessionId.length > 8 ? sessionId.substring(0, 8) : sessionId;
    return ExportedChat(
      text: utf8.decode(res.bodyBytes, allowMalformed: true),
      fileName: name.isNotEmpty ? name : 'chat-$short.$fmt',
      format: fmt,
    );
  }

  /// `POST /api/uploads` — sends a picked file to the user's storage on the
  /// gateway (raw body, the file name travels in the X-File-Name header).
  /// Needs the `userFiles` permission. Returns the stored upload.
  Future<UploadedFile> uploadFile({
    required String name,
    required List<int> bytes,
    required String mime,
  }) async {
    http.Response res;
    try {
      res = await _http
          .post(
            _uri('/api/uploads'),
            headers: {
              ...authHeaders,
              'Content-Type': mime,
              'X-File-Name': Uri.encodeComponent(name),
            },
            body: bytes,
          )
          .timeout(const Duration(minutes: 3));
    } on TimeoutException {
      throw ApiException('Upload timed out');
    } on SocketException catch (e) {
      throw ApiException('Cannot reach bridge (${e.message})');
    } on HttpException catch (e) {
      throw ApiException('HTTP error: ${e.message}');
    }
    Map<String, dynamic>? j;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) j = decoded;
    } catch (_) {}
    if (res.statusCode == 200 && j != null && j['ok'] == true && j['upload'] is Map) {
      return UploadedFile.fromJson(Map<String, dynamic>.from(j['upload'] as Map));
    }
    final code = _errorCode(j);
    final msg = _errorMessage(j);
    final text = switch (code) {
      'too_large' => 'The file is too large (max 25 MB)',
      'not_supported' => 'This harness does not support attachments',
      'insufficient_scope' => 'This device is not allowed to upload files (the "User files" permission is off)',
      _ => msg.isNotEmpty ? msg : 'Upload failed (${res.statusCode})',
    };
    throw ApiException(text, res.statusCode, code);
  }

  /// `POST /api/events/focus` — switch which session the open SSE stream is
  /// watching (empty ids clear the focus). Older gateways answer 404.
  Future<void> eventsFocus({required String streamId, required String projectId, required String sessionId}) async {
    await _post('/api/events/focus', body: {'streamId': streamId, 'projectId': projectId, 'sessionId': sessionId});
  }

  void close() {
    _closed = true;
    try {
      _events?.dispose();
    } catch (_) {}
    _events = null;
    _http.close();
  }
}

/// Persisted connection settings (bridge URL + token + device permissions).
class SavedConnection {
  const SavedConnection({
    required this.baseUrl,
    required this.token,
    this.hostname,
    this.scopes,
    this.deviceName,
    this.isMaster = false,
  });

  final String baseUrl;
  final String token;
  final String? hostname;
  final List<String>? scopes;
  final String? deviceName;
  final bool isMaster;
}

class ConnectionStore {
  static const _kUrl = 'bridge_url';
  static const _kToken = 'bridge_token';
  static const _kHost = 'bridge_hostname';
  static const _kScopes = 'bridge_scopes';
  static const _kDevice = 'bridge_device';
  static const _kMaster = 'bridge_master';

  static SavedConnection? load(SharedPreferences prefs) {
    final url = prefs.getString(_kUrl);
    final token = prefs.getString(_kToken);
    if (url == null || url.isEmpty || token == null || token.isEmpty) return null;
    final scopesRaw = prefs.getString(_kScopes);
    final scopes = scopesRaw == null || scopesRaw.isEmpty ? null : scopesRaw.split(',').where((s) => s.isNotEmpty).toList();
    return SavedConnection(
      baseUrl: url,
      token: token,
      hostname: prefs.getString(_kHost),
      scopes: scopes,
      deviceName: prefs.getString(_kDevice),
      isMaster: prefs.getBool(_kMaster) ?? false,
    );
  }

  static Future<void> save(SharedPreferences prefs, SavedConnection c) async {
    await prefs.setString(_kUrl, c.baseUrl);
    await prefs.setString(_kToken, c.token);
    if (c.hostname != null) await prefs.setString(_kHost, c.hostname!);
    if (c.scopes != null) await prefs.setString(_kScopes, c.scopes!.join(','));
    if (c.deviceName != null) await prefs.setString(_kDevice, c.deviceName!);
    await prefs.setBool(_kMaster, c.isMaster);
  }

  static Future<void> clear(SharedPreferences prefs) async {
    await prefs.remove(_kUrl);
    await prefs.remove(_kToken);
    await prefs.remove(_kHost);
    await prefs.remove(_kScopes);
    await prefs.remove(_kDevice);
    await prefs.remove(_kMaster);
  }
}
