import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart' show normalizeBridgeAddress;

/// Device credentials the phone keeps for a PC it was remembered on.
class HostCredential {
  const HostCredential({this.deviceId, required this.token});

  final String? deviceId;

  /// The device key the PC handed out when it remembered this phone.
  final String token;
}

/// Persistent phone identity for the passwordless login:
///   - a random `clientId` generated once per app install;
///   - per-host device credentials (the device id + device key received when
///     the PC remembered this phone).
///
/// They survive "Disconnect" (only "Disconnect & revoke access" forgets them),
/// so a remembered device can reconnect to the same PC without a password.
class DeviceIdentityStore {
  static const _kClientId = 'client_id_v1';
  static const _kHosts = 'host_credentials_v1';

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

  static Map<String, dynamic> _all(SharedPreferences prefs) {
    final raw = prefs.getString(_kHosts);
    if (raw == null || raw.isEmpty) return {};
    try {
      final j = jsonDecode(raw);
      if (j is Map) return Map<String, dynamic>.from(j);
    } catch (_) {}
    return {};
  }

  static HostCredential? load(SharedPreferences prefs, String baseUrl) {
    final all = _all(prefs);
    final e = all[_norm(baseUrl)];
    if (e is! Map) return null;
    final token = '${e['token'] ?? ''}'.trim();
    if (token.isEmpty) return null;
    final deviceId = '${e['deviceId'] ?? ''}'.trim();
    return HostCredential(deviceId: deviceId.isEmpty ? null : deviceId, token: token);
  }

  static Future<void> save(SharedPreferences prefs, String baseUrl, {String? deviceId, required String token}) async {
    final all = _all(prefs);
    final key = _norm(baseUrl);
    final prev = all[key] is Map ? Map<String, dynamic>.from(all[key] as Map) : <String, dynamic>{};
    final out = <String, dynamic>{
      ...prev,
      'token': token,
      if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
    };
    all[key] = out;
    await prefs.setString(_kHosts, jsonEncode(all));
  }

  static Future<void> remove(SharedPreferences prefs, String baseUrl) async {
    final all = _all(prefs);
    if (all.remove(_norm(baseUrl)) != null) {
      await prefs.setString(_kHosts, jsonEncode(all));
    }
  }
}
