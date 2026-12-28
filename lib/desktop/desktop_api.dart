import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'desktop_models.dart';

/// Error returned by the gateway or the desktop app's transport layer.
/// [code] carries the gateway's machine code (`scopes_required`, `timeout`…)
/// so the UI can show a localized explanation; [message] is the fallback.
class DesktopApiException implements Exception {
  DesktopApiException(this.message, {this.code = '', this.statusCode = 0});

  final String message;
  final String code;
  final int statusCode;

  @override
  String toString() => message;
}

/// Loopback client for one gateway instance. Admin calls are authorised by
/// loopback + the `x-pocketharness-admin` header, exactly like /admin.
class DesktopApi {
  DesktopApi({required this.port, http.Client? client}) : _client = client ?? http.Client();

  final int port;
  final http.Client _client;

  String get baseUrl => 'http://127.0.0.1:$port';
  static const Map<String, String> _headers = {
    'x-pocketharness-admin': '1',
    'content-type': 'application/json',
    'accept': 'application/json',
  };

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    http.Response res;
    try {
      if (method == 'GET') {
        res = await _client.get(uri, headers: _headers).timeout(timeout);
      } else {
        res = await _client.post(uri, headers: _headers, body: jsonEncode(body ?? const <String, dynamic>{})).timeout(timeout);
      }
    } on TimeoutException {
      throw DesktopApiException('The gateway did not answer in time', code: 'timeout');
    } catch (e) {
      throw DesktopApiException('Could not reach the gateway on $baseUrl', code: 'unreachable');
    }
    Map<String, dynamic> map;
    try {
      map = (jsonDecode(res.body) as Map).cast<String, dynamic>();
    } catch (_) {
      throw DesktopApiException('Unexpected answer from the gateway (${res.statusCode})', code: 'bad_response', statusCode: res.statusCode);
    }
    if (res.statusCode >= 400 || map['ok'] == false) {
      final err = map['error'];
      if (err is Map) {
        throw DesktopApiException('${err['message'] ?? 'Request failed'}', code: '${err['code'] ?? ''}', statusCode: res.statusCode);
      }
      throw DesktopApiException('Request failed (${res.statusCode})', statusCode: res.statusCode);
    }
    return map;
  }

  Future<GatewayHealth> health() async => GatewayHealth.fromJson(await _send('GET', '/api/health', timeout: const Duration(seconds: 4)));
  Future<Overview> overview() async => Overview.fromJson(await _send('GET', '/api/admin/overview'));
  Future<NetStatus> net() async => NetStatus.fromJson(await _send('GET', '/api/admin/net'));
  Future<NetStatus> setNet(String variant, bool enabled) async =>
      NetStatus.fromJson(await _send('POST', '/api/admin/net', body: {'variant': variant, 'enabled': enabled}));

  Future<void> openFirewall() async {
    await _send('POST', '/api/admin/net/firewall', body: const {}, timeout: const Duration(seconds: 250));
  }

  Future<PairPayload> pair({bool refresh = false}) async =>
      PairPayload.fromJson(await _send('GET', '/api/admin/pair${refresh ? '?refresh=1' : ''}'));
  Future<PairPayload> newPairCode() async => PairPayload.fromJson(await _send('POST', '/api/admin/pair-code'));

  Future<List<AuditEvent>> audit({int limit = 80}) async {
    final m = await _send('GET', '/api/admin/audit?limit=$limit');
    final list = m['events'];
    return (list is List ? list : const []).map(AuditEvent.fromJson).toList(growable: false);
  }

  Future<void> setPassword(String password) async {
    await _send('POST', '/api/admin/password', body: {'password': password});
  }

  Future<void> clearPassword() async {
    await _send('POST', '/api/admin/password/clear', body: const {});
  }

  Future<void> approve(String id, List<String> scopes, bool remember) async {
    await _send('POST', '/api/admin/approve', body: {'id': id, 'scopes': scopes, 'remember': remember});
  }

  Future<void> deny(String id) async {
    await _send('POST', '/api/admin/deny', body: {'id': id});
  }

  Future<void> revoke(String id) async {
    await _send('POST', '/api/admin/revoke', body: {'id': id});
  }

  Future<List<String>> setScopes(String id, List<String> scopes) async {
    final m = await _send('POST', '/api/admin/scopes', body: {'id': id, 'scopes': scopes});
    final out = m['scopes'];
    return out is List ? out.map((e) => '$e').toList(growable: false) : scopes;
  }

  Future<HostStatus> hostStatus() async => HostStatus.fromJson(await _send('GET', '/api/admin/host'));

  Future<void> disconnectHost([String? deviceId]) async {
    await _send('POST', '/api/admin/host/disconnect', body: {'deviceId': ?deviceId});
  }

  void close() => _client.close();
}
