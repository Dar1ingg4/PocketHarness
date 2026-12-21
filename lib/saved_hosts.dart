import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart' show kDefaultBridgePort, normalizeBridgeAddress, prettyBridgeAddress;

/// Splits `100.64.0.10:8787`, `my-pc`, `http://host:9000` into host + port.
/// The port defaults to 8787 when not given.
({String host, String port}) splitHostPort(String raw) {
  var s = prettyBridgeAddress(raw);
  if (s.startsWith('https://')) s = s.substring(8);
  final slash = s.indexOf('/');
  if (slash >= 0) s = s.substring(0, slash);
  if (s.startsWith('[')) {
    final end = s.indexOf(']');
    if (end > 0) {
      final host = s.substring(1, end);
      final rest = s.substring(end + 1);
      final port = rest.startsWith(':') && rest.length > 1 ? rest.substring(1) : '';
      return (host: host, port: port.isEmpty ? '$kDefaultBridgePort' : port);
    }
  }
  final colon = s.lastIndexOf(':');
  if (colon > 0 && colon == s.indexOf(':') && colon < s.length - 1) {
    final maybePort = s.substring(colon + 1);
    if (RegExp(r'^\d+$').hasMatch(maybePort)) return (host: s.substring(0, colon), port: maybePort);
  }
  return (host: s, port: '$kDefaultBridgePort');
}

/// Joins host and port back into the short `host:port` form.
String joinHostPort(String host, String port) {
  final h = host.trim();
  final p = port.trim().isEmpty ? '$kDefaultBridgePort' : port.trim();
  if (h.contains(':') && !h.startsWith('[')) return '[$h]:$p';
  return '$h:$p';
}

/// A PC the user saved for quick connections ("100.64.0.10:8787").
class SavedHost {
  const SavedHost({this.name = '', required this.address});

  /// Optional human-friendly label ("Home PC"). Empty -> show the address.
  final String name;

  /// What the user typed: host or host:port, without scheme.
  final String address;

  String get label => name.trim().isNotEmpty ? name.trim() : address;
  String get baseUrl => normalizeBridgeAddress(address);
  String get id => baseUrl.toLowerCase();

  Map<String, dynamic> toJson() => {'name': name, 'address': address};

  static SavedHost? fromJson(dynamic j) {
    if (j is! Map) return null;
    final address = '${j['address'] ?? ''}'.trim();
    if (address.isEmpty) return null;
    return SavedHost(name: '${j['name'] ?? ''}'.trim(), address: prettyBridgeAddress(address));
  }

  @override
  bool operator ==(Object other) => other is SavedHost && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Persists the quick-connect list in SharedPreferences.
class HostStore {
  static const _kHosts = 'saved_hosts_v1';

  static List<SavedHost> load(SharedPreferences prefs) {
    final raw = prefs.getString(_kHosts);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      final out = <SavedHost>[];
      for (final e in list) {
        final h = SavedHost.fromJson(e);
        if (h != null && !out.any((x) => x.id == h.id)) out.add(h);
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(SharedPreferences prefs, List<SavedHost> hosts) async {
    await prefs.setString(_kHosts, jsonEncode(hosts.map((h) => h.toJson()).toList()));
  }

  /// Adds a host or updates the label of an existing one. Returns the new list.
  static Future<List<SavedHost>> add(SharedPreferences prefs, SavedHost host) async {
    final list = load(prefs);
    final i = list.indexWhere((h) => h.id == host.id);
    if (i >= 0) {
      list[i] = host;
    } else {
      list.add(host);
    }
    await _save(prefs, list);
    return list;
  }

  static Future<List<SavedHost>> remove(SharedPreferences prefs, String id) async {
    final list = load(prefs)..removeWhere((h) => h.id == id);
    await _save(prefs, list);
    return list;
  }
}
