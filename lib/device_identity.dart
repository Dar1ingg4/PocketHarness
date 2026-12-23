import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'models.dart';

/// Device credentials the phone keeps for a PC it was remembered on.
class HostCredential {
  const HostCredential({this.deviceId, required this.token, this.hostId});

  final String? deviceId;

  /// The device key the PC handed out when it remembered this phone.
  final String token;

  /// Stable non-secret id of the PC (`/api/auth/info`). The same PC behind
  /// Tailscale and Wi-Fi has the same id, so a device remembered through one
  /// address signs in without a password through the other too.
  final String? hostId;
}

/// Result of looking up a remembered device for a gateway address: the
/// credential to try (if any) and the gateway info fetched along the way.
class HostResolution {
  const HostResolution({this.credential, this.info});

  final HostCredential? credential;
  final AuthInfo? info;
}

/// Persistent phone identity for the passwordless login:
///   - a random `clientId` generated once per app install;
///   - per-host device credentials (the device id + device key received when
///     the PC remembered this phone).
///
/// Credentials are stored under the gateway address and under the PC's stable
/// [AuthInfo.hostId], so switching between Tailscale and Wi-Fi on the same PC
/// keeps the phone remembered. They survive "Disconnect" (only "Disconnect &
/// revoke access" forgets them), so a remembered device can reconnect to the
/// same PC without a password.
class DeviceIdentityStore {
  static const _kClientId = 'client_id_v1';
  static const _kHosts = 'host_credentials_v1';
  static const _kHostIds = 'host_credentials_by_host_v1';

  static String _norm(String baseUrl) => normalizeBridgeAddress(baseUrl).toLowerCase();

  /// Stable per-install id the PC binds a remembered device to.
  static Future<String> clientId(SharedPreferences prefs) async {
    final existing = prefs.getString(_kClientId);
    if (existing != null && RegExp(r'^[a-f0-9]{32}$').hasMatch(existing)) return existing;
    final rnd = Random.secure();
    final id = List<int>.generate(16, (_) => rnd.nextInt(256)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    await prefs.setString(_kClientId, id);
    return id;
  }

  static Map<String, dynamic> _readMap(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final j = jsonDecode(raw);
      if (j is Map) return Map<String, dynamic>.from(j);
    } catch (_) {}
    return {};
  }

  static HostCredential? _cred(dynamic e) {
    if (e is! Map) return null;
    final token = '${e['token'] ?? ''}'.trim();
    if (token.isEmpty) return null;
    final deviceId = '${e['deviceId'] ?? ''}'.trim();
    final hostId = '${e['hostId'] ?? ''}'.trim();
    return HostCredential(
      deviceId: deviceId.isEmpty ? null : deviceId,
      token: token,
      hostId: hostId.isEmpty ? null : hostId,
    );
  }

  /// Credential saved for this exact gateway address.
  static HostCredential? load(SharedPreferences prefs, String baseUrl) {
    return _cred(_readMap(prefs, _kHosts)[_norm(baseUrl)]);
  }

  /// Credential saved for this PC identity (shared by all of its addresses).
  static HostCredential? loadByHostId(SharedPreferences prefs, String hostId) {
    final id = hostId.trim();
    if (id.isEmpty) return null;
    final e = _readMap(prefs, _kHostIds)[id];
    final c = _cred(e);
    if (c == null) return null;
    return HostCredential(deviceId: c.deviceId, token: c.token, hostId: id);
  }

  /// Looks up the remembered device credential for [baseUrl], also asking the
  /// gateway for its `hostId` so a PC remembered via Tailscale is recognised
  /// when the phone connects through Wi-Fi (and vice versa). The gateway info
  /// is returned too, so callers do not fetch `/api/auth/info` twice.
  static Future<HostResolution> resolveWithInfo(
    SharedPreferences prefs,
    String baseUrl, {
    http.Client? httpClient,
  }) async {
    final byUrl = load(prefs, baseUrl);
    final info = await ApiClient.authInfo(baseUrl: baseUrl, httpClient: httpClient);
    final hostId = info?.hostId.trim() ?? '';
    if (hostId.isNotEmpty) {
      final byHost = loadByHostId(prefs, hostId);
      if (byHost != null) return HostResolution(credential: byHost, info: info);
    }
    return HostResolution(credential: byUrl, info: info);
  }

  static Future<HostCredential?> resolve(
    SharedPreferences prefs,
    String baseUrl, {
    http.Client? httpClient,
  }) async {
    return (await resolveWithInfo(prefs, baseUrl, httpClient: httpClient)).credential;
  }

  static Future<void> save(
    SharedPreferences prefs,
    String baseUrl, {
    String? deviceId,
    required String token,
    String? hostId,
  }) async {
    final hosts = _readMap(prefs, _kHosts);
    final ids = _readMap(prefs, _kHostIds);
    final key = _norm(baseUrl);
    final prev = hosts[key] is Map ? Map<String, dynamic>.from(hosts[key] as Map) : <String, dynamic>{};
    final effectiveHostId = (hostId ?? '').trim().isNotEmpty ? hostId!.trim() : '${prev['hostId'] ?? ''}'.trim();
    final out = <String, dynamic>{
      ...prev,
      'token': token,
      if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
      if (effectiveHostId.isNotEmpty) 'hostId': effectiveHostId,
    };
    hosts[key] = out;
    if (effectiveHostId.isNotEmpty) {
      ids[effectiveHostId] = {
        'token': token,
        if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
      };
    }
    await prefs.setString(_kHosts, jsonEncode(hosts));
    await prefs.setString(_kHostIds, jsonEncode(ids));
  }

  /// Forgets the credential for [baseUrl]. When the PC identity (`hostId`) is
  /// known, every address of that PC (Tailscale and Wi-Fi) is forgotten too —
  /// this is what "Revoke access" must do.
  static Future<void> remove(SharedPreferences prefs, String baseUrl, {String? hostId}) async {
    final hosts = _readMap(prefs, _kHosts);
    final ids = _readMap(prefs, _kHostIds);
    final key = _norm(baseUrl);
    final prev = hosts[key] is Map ? Map<String, dynamic>.from(hosts[key] as Map) : <String, dynamic>{};
    final targetHost = (hostId ?? '').trim().isNotEmpty ? hostId!.trim() : '${prev['hostId'] ?? ''}'.trim();
    var changed = false;
    if (hosts.remove(key) != null) changed = true;
    if (targetHost.isNotEmpty) {
      if (ids.remove(targetHost) != null) changed = true;
      final purge = hosts.entries.where((e) => e.value is Map && '${(e.value as Map)['hostId'] ?? ''}' == targetHost).map((e) => e.key).toList();
      for (final k in purge) {
        hosts.remove(k);
        changed = true;
      }
    }
    if (changed) {
      await prefs.setString(_kHosts, jsonEncode(hosts));
      await prefs.setString(_kHostIds, jsonEncode(ids));
    }
  }
}
