import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A PocketHarness gateway found on the local network by a UDP broadcast probe.
///
/// The gateway answers on the same port number as its HTTP listener:
///   {"app":"pocketharness","discovery":1,"v":1,"name":"HomePC","port":8787,
///    "version":"2.0.0","harness":"bionic","tls":false,
///    "addresses":[{"kind":"wifi","address":"192.168.1.3"}]}
class DiscoveredHost {
  const DiscoveredHost({
    required this.name,
    required this.address,
    required this.port,
    this.version = '',
    this.harness = '',
    this.tls = false,
    this.addresses = const [],
  });

  final String name;

  /// The best address to reach this PC: the one in the phone's subnet when
  /// possible, otherwise the sender's address.
  final String address;
  final int port;
  final String version;
  final String harness;
  final bool tls;
  final List<({String kind, String address})> addresses;

  String get id => '${address.toLowerCase()}:$port';
  String get label => name.isNotEmpty ? name : address;

  /// Address for the connect field: `host:port` (or `https://host:port`).
  String get appAddress {
    final h = address.contains(':') && !address.startsWith('[') ? '[$address]' : address;
    final s = '$h:$port';
    return tls ? 'https://$s' : s;
  }

  /// Short note for the host list: harness id and gateway version.
  String get detail {
    final parts = <String>[
      address,
      if (harness.isNotEmpty) harness,
      if (version.isNotEmpty) 'v$version',
    ];
    return parts.join(' · ');
  }
}

const String kDiscoveryProbeJson = '{"app":"pocketharness","discover":1,"v":1}';
const int kDiscoveryDefaultPort = 8787;

/// `255.255.255.255` plus the directed broadcast of every local IPv4 /24
/// (e.g. `192.168.1.3` -> `192.168.1.255`). Many Android builds drop the
/// limited broadcast on Wi-Fi, so the directed ones make the probe reliable.
List<String> discoveryBroadcastTargets([List<String> localAddresses = const []]) {
  final out = <String>['255.255.255.255'];
  for (final raw in localAddresses) {
    final addr = _ipv4ToInt(raw);
    if (addr == null) continue;
    // Skip loopback and link-local.
    if ((addr >> 24) == 127) continue;
    if ((addr & 0xFFFF0000) == 0xA9FE0000) continue;
    final bcast = (addr & 0xFFFFFF00) | 0x000000FF;
    final s = _intToIpv4(bcast);
    if (!out.contains(s)) out.add(s);
  }
  return out;
}

/// Parses one UDP answer. Returns null for anything that is not a
/// PocketHarness discovery reply. [senderAddress] is used as a fallback when
/// the answer carries no usable addresses (and helps pick the address that is
/// on the same subnet as the phone).
DiscoveredHost? parseDiscoveryReply(String raw, {String? senderAddress}) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    return null;
  }
  if (decoded is! Map) return null;
  if (decoded['app'] != 'pocketharness') return null;
  final flag = decoded['discovery'];
  if (flag != 1 && flag != true) return null;

  final port = decoded['port'] is int ? decoded['port'] as int : int.tryParse('${decoded['port'] ?? ''}');
  if (port == null || port < 1 || port > 65535) return null;

  final addresses = <({String kind, String address})>[];
  final rawList = decoded['addresses'];
  if (rawList is List) {
    for (final e in rawList) {
      if (e is! Map) continue;
      final address = '${e['address'] ?? ''}'.trim();
      if (address.isEmpty) continue;
      final kind = '${e['kind'] ?? ''}'.trim();
      if (kind != 'wifi' && kind != 'tailscale') continue;
      if (addresses.any((a) => a.address == address)) continue;
      addresses.add((kind: kind, address: address));
    }
  }

  final best = _pickAddress(addresses.map((a) => a.address).toList(), senderAddress) ??
      (senderAddress != null && senderAddress.trim().isNotEmpty ? senderAddress.trim() : null);
  if (best == null) return null;

  return DiscoveredHost(
    name: '${decoded['name'] ?? ''}'.trim(),
    address: best,
    port: port,
    version: '${decoded['version'] ?? ''}'.trim(),
    harness: '${decoded['harness'] ?? ''}'.trim(),
    tls: decoded['tls'] == true,
    addresses: addresses,
  );
}

String? _pickAddress(List<String> addresses, String? sender) {
  if (addresses.isEmpty) return null;
  final senderInt = sender == null ? null : _ipv4ToInt(sender);
  if (senderInt != null) {
    for (final a in addresses) {
      final ai = _ipv4ToInt(a);
      if (ai != null && (ai >> 8) == (senderInt >> 8)) return a;
    }
    // Same sender as reported by the OS is always reachable.
    for (final a in addresses) {
      if (a == sender) return a;
    }
  }
  // Prefer a Wi-Fi address over Tailscale when the phone's network is unknown.
  for (final a in addresses) {
    final ai = _ipv4ToInt(a);
    if (ai != null && (ai >> 24) == 100) continue; // 100.64.0.0/10 CGNAT (Tailscale)
    if (ai != null) return a;
  }
  return addresses.first;
}

int? _ipv4ToInt(String raw) {
  final parts = raw.trim().split('.');
  if (parts.length != 4) return null;
  var v = 0;
  for (final p in parts) {
    final n = int.tryParse(p);
    if (n == null || n < 0 || n > 255) return null;
    v = (v << 8) | n;
  }
  return v;
}

String _intToIpv4(int v) => '${(v >> 24) & 255}.${(v >> 16) & 255}.${(v >> 8) & 255}.${v & 255}';

/// Local IPv4 addresses of the phone (non-loopback), used to compute the
/// directed broadcast targets. Failures are ignored.
Future<List<String>> localIPv4Addresses() async {
  final out = <String>[];
  try {
    final ifaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
    for (final i in ifaces) {
      for (final a in i.addresses) {
        if (!out.contains(a.address)) out.add(a.address);
      }
    }
  } catch (_) {}
  return out;
}

/// Broadcasts the discovery probe and collects answers for [timeout].
/// Never throws: network errors simply produce an empty list.
///
/// [targetsOverride] and [localAddressesOverride] exist for tests.
Future<List<DiscoveredHost>> discoverPocketHarnessHosts({
  Duration timeout = const Duration(milliseconds: 2200),
  int port = kDiscoveryDefaultPort,
  List<String>? targetsOverride,
  List<String>? localAddressesOverride,
}) async {
  RawDatagramSocket? socket;
  final found = <String, DiscoveredHost>{};
  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0, reuseAddress: true);
    try {
      socket.broadcastEnabled = true;
    } catch (_) {}
    final targets = targetsOverride ?? discoveryBroadcastTargets(localAddressesOverride ?? await localIPv4Addresses());
    final probe = utf8.encode(kDiscoveryProbeJson);

    void sendProbe() {
      for (final t in targets) {
        try {
          socket?.send(probe, InternetAddress(t), port);
        } catch (_) {}
      }
    }

    final done = Completer<void>();
    final sub = socket.listen((event) {
      if (event != RawSocketEvent.read) return;
      while (true) {
        final dg = socket?.receive();
        if (dg == null) break;
        try {
          final text = utf8.decode(dg.data, allowMalformed: true);
          final host = parseDiscoveryReply(text, senderAddress: dg.address.address);
          if (host != null) found[host.id] = host;
        } catch (_) {}
      }
    }, onError: (_) {}, cancelOnError: false);

    sendProbe();
    final second = Timer(const Duration(milliseconds: 450), () {
      if (!done.isCompleted) sendProbe();
    });
    final finish = Timer(timeout, () {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    second.cancel();
    finish.cancel();
    await sub.cancel();
  } catch (_) {
    // Discovery is best-effort.
  } finally {
    try {
      socket?.close();
    } catch (_) {}
  }
  final list = found.values.toList()..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  return list;
}
