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

/// True when the address is in the Tailscale CGNAT range 100.64.0.0/10.
bool isTailscaleAddress(String address) {
  final host = splitHostPort(address).host;
  final parts = host.split('.');
  if (parts.length != 4) return false;
  final a = int.tryParse(parts[0]);
  final b = int.tryParse(parts[1]);
  if (a != 100 || b == null) return false;
  return b >= 64 && b <= 127;
}

/// A PC the user saved for quick connections ("100.64.0.10:8787").
class SavedHost {
  const SavedHost({this.name = '', required this.address, this.hostId = ''});

  /// Optional human-friendly label ("Home PC"). Empty -> show the address.
  final String name;

  /// What the user typed: host or host:port, without scheme.
  final String address;

  /// Stable id of the PC (`/api/auth/info`), so the same PC saved under one
  /// address is recognised through its other address too.
  final String hostId;

  String get label => name.trim().isNotEmpty ? name.trim() : address;
  String get baseUrl => normalizeBridgeAddress(address);
  String get id => baseUrl.toLowerCase();

  Map<String, dynamic> toJson() => {'name': name, 'address': address, if (hostId.isNotEmpty) 'hostId': hostId};

  SavedHost copyWith({String? name, String? address, String? hostId}) => SavedHost(
        name: name ?? this.name,
        address: address ?? this.address,
        hostId: hostId ?? this.hostId,
      );

  static SavedHost? fromJson(dynamic j) {
    if (j is! Map) return null;
    final address = '${j['address'] ?? ''}'.trim();
    if (address.isEmpty) return null;
    return SavedHost(
      name: '${j['name'] ?? ''}'.trim(),
      address: prettyBridgeAddress(address),
      hostId: '${j['hostId'] ?? ''}'.trim(),
    );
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

  /// Stores the PC's stable id on the saved host with this address.
  static Future<List<SavedHost>> setHostId(SharedPreferences prefs, String address, String hostId) async {
    final host = hostId.trim();
    if (host.isEmpty) return load(prefs);
    final key = normalizeBridgeAddress(address).toLowerCase();
    final list = load(prefs);
    var changed = false;
    for (var i = 0; i < list.length; i++) {
      if (list[i].id == key && list[i].hostId != host) {
        list[i] = list[i].copyWith(hostId: host);
        changed = true;
      }
    }
    if (changed) await _save(prefs, list);
    return list;
  }
}

/// Remembers which address of one PC works on which network: the Tailscale
/// address (100.64.0.0/10) and the Wi-Fi (LAN) address, keyed by `hostId`.
/// A phone that connected to the PC through Wi-Fi and later opens its saved
/// host on mobile data uses the Tailscale address automatically (and vice versa).
class HostAddressBook {
  static const _kBook = 'host_addresses_v1';

  static Map<String, dynamic> _read(SharedPreferences prefs) {
    final raw = prefs.getString(_kBook);
    if (raw == null || raw.isEmpty) return {};
    try {
      final j = jsonDecode(raw);
      if (j is Map) return Map<String, dynamic>.from(j);
    } catch (_) {}
    return {};
  }

  /// Records [address] as the working address of [hostId] for the current
  /// network kind.
  static Future<void> remember(SharedPreferences prefs, String hostId, String address, String networkType) async {
    final id = hostId.trim();
    final pretty = prettyBridgeAddress(address);
    if (id.isEmpty || pretty.isEmpty) return;
    final String kind;
    if (isTailscaleAddress(pretty)) {
      kind = 'tailscale';
    } else if (networkType == 'wifi') {
      kind = 'wifi';
    } else {
      return; // Unknown role for this network: do not guess.
    }
    final book = _read(prefs);
    final cur = book[id] is Map ? Map<String, dynamic>.from(book[id] as Map) : <String, dynamic>{};
    if (cur[kind] == pretty && cur['updatedAt'] != null) return;
    cur[kind] = pretty;
    cur['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
    book[id] = cur;
    await prefs.setString(_kBook, jsonEncode(book));
  }

  static Map<String, String> entries(SharedPreferences prefs, String hostId) {
    final id = hostId.trim();
    if (id.isEmpty) return const {};
    final raw = _read(prefs)[id];
    if (raw is! Map) return const {};
    final out = <String, String>{};
    for (final k in const ['tailscale', 'wifi']) {
      final v = '${raw[k] ?? ''}'.trim();
      if (v.isNotEmpty) out[k] = v;
    }
    return out;
  }

  /// The address of [h] that should work on [networkType]: Wi-Fi address on
  /// Wi-Fi, Tailscale address on mobile data; the saved address otherwise.
  static String pick(SharedPreferences prefs, SavedHost h, String networkType) {
    final known = entries(prefs, h.hostId);
    if (known.isNotEmpty) {
      if (networkType == 'wifi' && known['wifi'] != null) return known['wifi']!;
      if (networkType != 'wifi' && known['tailscale'] != null) return known['tailscale']!;
      if (known['tailscale'] != null && known['wifi'] == null) return known['tailscale']!;
      if (known['wifi'] != null && known['tailscale'] == null) return known['wifi']!;
    }
    return h.address;
  }

  /// All known addresses to probe when checking whether the host is online.
  static List<String> probeAddresses(SharedPreferences prefs, SavedHost h, String networkType) {
    final picked = pick(prefs, h, networkType);
    final known = entries(prefs, h.hostId);
    final out = <String>[picked];
    for (final v in known.values) {
      if (!out.contains(v)) out.add(v);
    }
    if (!out.contains(h.address)) out.add(h.address);
    return out;
  }

  static Future<void> forget(SharedPreferences prefs, String hostId) async {
    final id = hostId.trim();
    if (id.isEmpty) return;
    final book = _read(prefs);
    if (book.remove(id) != null) await prefs.setString(_kBook, jsonEncode(book));
  }
}
