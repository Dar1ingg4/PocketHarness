// Typed views over the gateway's /api/admin/* JSON. Parsing is lenient on
// purpose: the desktop app should keep working when the bridge adds fields.

int _int(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

int? _intOrNull(dynamic v) {
  if (v == null) return null;
  final n = _int(v);
  return n == 0 ? null : n;
}

String _str(dynamic v, [String fallback = '']) => v == null ? fallback : '$v';

List<String> _strList(dynamic v) => v is List ? v.map((e) => '$e').toList(growable: false) : const [];

Map<String, dynamic> _map(dynamic v) => v is Map ? v.cast<String, dynamic>() : const {};

class ScopeInfo {
  const ScopeInfo({required this.id, required this.label});
  final String id;
  final String label;

  factory ScopeInfo.fromJson(dynamic j) {
    final m = _map(j);
    return ScopeInfo(id: _str(m['id']), label: _str(m['label']));
  }
}

class PendingRequest {
  const PendingRequest({
    required this.id,
    required this.deviceName,
    required this.platform,
    required this.ip,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.want,
  });

  final String id;
  final String deviceName;
  final String platform;
  final String ip;
  final String status;
  final String? want;
  final int createdAt;
  final int expiresAt;

  bool get isPending => status == 'pending';
  bool get isHostRequest => want == 'host';

  factory PendingRequest.fromJson(dynamic j) {
    final m = _map(j);
    return PendingRequest(
      id: _str(m['id']),
      deviceName: _str(m['deviceName'], 'Remote device'),
      platform: _str(m['platform']),
      ip: _str(m['ip']),
      status: _str(m['status'], 'pending'),
      want: m['want'] == null ? null : _str(m['want']),
      createdAt: _int(m['createdAt']),
      expiresAt: _int(m['expiresAt']),
    );
  }
}

class DeviceInfo {
  const DeviceInfo({
    required this.id,
    required this.name,
    required this.platform,
    required this.scopes,
    required this.remembered,
    this.createdAt,
    this.lastSeenAt,
    this.createdIp = '',
    this.lastSeenIp = '',
    this.expiresAt,
  });

  final String id;
  final String name;
  final String platform;
  final List<String> scopes;
  final bool remembered;
  final int? createdAt;
  final int? lastSeenAt;
  final String createdIp;
  final String lastSeenIp;
  final int? expiresAt;

  factory DeviceInfo.fromJson(dynamic j) {
    final m = _map(j);
    return DeviceInfo(
      id: _str(m['id']),
      name: _str(m['name'], 'Remote device'),
      platform: _str(m['platform']),
      scopes: _strList(m['scopes']),
      remembered: m['remembered'] == true,
      createdAt: _intOrNull(m['createdAt']),
      lastSeenAt: _intOrNull(m['lastSeenAt']),
      createdIp: _str(m['createdIp']),
      lastSeenIp: _str(m['lastSeenIp']),
      expiresAt: _intOrNull(m['expiresAt']),
    );
  }
}

class Overview {
  const Overview({
    required this.version,
    required this.hostname,
    required this.passwordSet,
    required this.passwordUpdatedAt,
    required this.scopes,
    required this.pending,
    required this.devices,
    required this.serverTime,
    this.masterKeyCreatedAt,
    this.masterKeyRotatedAt,
  });

  final String version;
  final String hostname;
  final bool passwordSet;
  final int? passwordUpdatedAt;
  final List<ScopeInfo> scopes;
  final List<PendingRequest> pending;
  final List<DeviceInfo> devices;
  final int serverTime;

  /// When the master key on this PC was created and last rotated (ms epoch).
  final int? masterKeyCreatedAt;
  final int? masterKeyRotatedAt;

  List<PendingRequest> get activePending => pending.where((p) => p.isPending).toList(growable: false);
  int get rememberedCount => devices.where((d) => d.remembered).length;

  factory Overview.fromJson(dynamic j) {
    final m = _map(j);
    return Overview(
      version: _str(m['version']),
      hostname: _str(m['hostname']),
      passwordSet: m['passwordSet'] == true,
      passwordUpdatedAt: _intOrNull(m['passwordUpdatedAt']),
      scopes: (m['scopes'] is List ? m['scopes'] as List : const []).map(ScopeInfo.fromJson).toList(growable: false),
      pending: (m['pending'] is List ? m['pending'] as List : const []).map(PendingRequest.fromJson).toList(growable: false),
      devices: (m['devices'] is List ? m['devices'] as List : const []).map(DeviceInfo.fromJson).toList(growable: false),
      serverTime: _int(m['serverTime']),
      masterKeyCreatedAt: m['masterKey'] is Map ? _intOrNull((m['masterKey'] as Map)['createdAt']) : null,
      masterKeyRotatedAt: m['masterKey'] is Map ? _intOrNull((m['masterKey'] as Map)['rotatedAt']) : null,
    );
  }
}

class NetCondition {
  const NetCondition({required this.ok, required this.text, this.fix});
  final bool ok;
  final String text;
  final String? fix;

  factory NetCondition.fromJson(dynamic j) {
    final m = _map(j);
    return NetCondition(ok: m['ok'] == true, text: _str(m['text']), fix: m['fix'] == null ? null : _str(m['fix']));
  }
}

class NetVariant {
  const NetVariant({
    required this.id,
    required this.label,
    required this.state,
    required this.enabled,
    required this.available,
    required this.bound,
    required this.conditions,
    this.address,
    this.hostPort,
    this.url,
    this.interfaceName,
  });

  final String id;
  final String label;

  /// 'ok' | 'off' | 'unavailable'
  final String state;
  final bool enabled;
  final bool available;
  final bool bound;
  final String? address;
  final String? hostPort;
  final String? url;
  final String? interfaceName;
  final List<NetCondition> conditions;

  bool get hasFirewallFix => conditions.any((c) => !c.ok && c.fix == 'firewall');

  factory NetVariant.fromJson(dynamic j) {
    final m = _map(j);
    return NetVariant(
      id: _str(m['id']),
      label: _str(m['label']),
      state: _str(m['state'], 'off'),
      enabled: m['enabled'] == true,
      available: m['available'] == true,
      bound: m['bound'] == true,
      address: m['address'] == null ? null : _str(m['address']),
      hostPort: m['hostPort'] == null ? null : _str(m['hostPort']),
      url: m['url'] == null ? null : _str(m['url']),
      interfaceName: m['interface'] == null ? null : _str(m['interface']),
      conditions: (m['conditions'] is List ? m['conditions'] as List : const []).map(NetCondition.fromJson).toList(growable: false),
    );
  }
}

class NetStatus {
  const NetStatus({required this.mode, required this.port, required this.variants, this.legacyHost});

  final String mode; // 'managed' | 'legacy'
  final String? legacyHost;
  final int port;
  final List<NetVariant> variants;

  bool get isLegacy => mode == 'legacy';
  NetVariant? variant(String id) {
    for (final v in variants) {
      if (v.id == id) return v;
    }
    return null;
  }

  factory NetStatus.fromJson(dynamic j) {
    final m = _map(j);
    return NetStatus(
      mode: _str(m['mode'], 'managed'),
      legacyHost: m['legacyHost'] == null ? null : _str(m['legacyHost']),
      port: _int(m['port']),
      variants: (m['variants'] is List ? m['variants'] as List : const []).map(NetVariant.fromJson).toList(growable: false),
    );
  }
}

class PairCode {
  const PairCode({required this.code, required this.expiresAt, required this.ttlMs});
  final String code;
  final int expiresAt;
  final int ttlMs;

  factory PairCode.fromJson(dynamic j) {
    final m = _map(j);
    return PairCode(code: _str(m['code']), expiresAt: _int(m['expiresAt']), ttlMs: _int(m['ttlMs']));
  }
}

class PairAddress {
  const PairAddress({
    required this.kind,
    required this.label,
    required this.address,
    required this.port,
    required this.scheme,
    required this.hostPort,
    required this.appAddress,
    required this.uri,
  });

  final String kind;
  final String label;
  final String address;
  final int port;
  final String scheme;
  final String hostPort;
  final String appAddress;
  final String uri;

  factory PairAddress.fromJson(dynamic j) {
    final m = _map(j);
    return PairAddress(
      kind: _str(m['kind']),
      label: _str(m['label']),
      address: _str(m['address']),
      port: _int(m['port']),
      scheme: _str(m['scheme'], 'http'),
      hostPort: _str(m['hostPort']),
      appAddress: _str(m['appAddress']),
      uri: _str(m['uri']),
    );
  }
}

class PairPayload {
  const PairPayload({
    required this.hostname,
    required this.port,
    required this.tls,
    required this.code,
    required this.addresses,
    required this.serverTime,
  });

  final String hostname;
  final int port;
  final bool tls;
  final PairCode? code;
  final List<PairAddress> addresses;
  final int serverTime;

  factory PairPayload.fromJson(dynamic j) {
    final m = _map(j);
    return PairPayload(
      hostname: _str(m['hostname']),
      port: _int(m['port']),
      tls: m['tls'] == true,
      code: m['code'] == null ? null : PairCode.fromJson(m['code']),
      addresses: (m['addresses'] is List ? m['addresses'] as List : const []).map(PairAddress.fromJson).toList(growable: false),
      serverTime: _int(m['serverTime']),
    );
  }
}

class AuditEvent {
  const AuditEvent({required this.time, required this.type, required this.data});

  final int time;
  final String type;
  final Map<String, dynamic> data;

  factory AuditEvent.fromJson(dynamic j) {
    final raw = _map(j);
    final data = <String, dynamic>{};
    raw.forEach((k, v) {
      if (k == 't' || k == 'type') return;
      data[k] = v;
    });
    return AuditEvent(time: _int(raw['t']), type: _str(raw['type'], 'event'), data: data);
  }
}

class HostStatus {
  const HostStatus({
    required this.connected,
    required this.deviceName,
    required this.platform,
    required this.capabilities,
    required this.pending,
    this.connectedAt,
    this.lastSeen,
  });

  final bool connected;
  final String deviceName;
  final String platform;
  final List<String> capabilities;
  final int pending;
  final int? connectedAt;
  final int? lastSeen;

  factory HostStatus.fromJson(dynamic j) {
    final m = _map(j);
    final device = _map(m['device']);
    final info = _map(m['info']);
    return HostStatus(
      connected: m['connected'] == true,
      deviceName: _str(device['name'], _str(info['name'], '')),
      platform: _str(device['platform'], _str(info['platform'], '')),
      capabilities: _strList(m['capabilities']),
      pending: _int(m['pending']),
      connectedAt: _intOrNull(m['connectedAt']),
      lastSeen: _intOrNull(m['lastSeen']),
    );
  }
}

/// Health payload of the gateway (`GET /api/health`), used for status and the
/// active harness name.
class GatewayHealth {
  const GatewayHealth({
    required this.version,
    required this.hostname,
    required this.harnessId,
    required this.harnessName,
    required this.capabilities,
    required this.offlineHint,
  });

  final String version;
  final String hostname;
  final String harnessId;
  final String harnessName;
  final List<String> capabilities;
  final String offlineHint;

  factory GatewayHealth.fromJson(dynamic j) {
    final m = _map(j);
    final h = _map(m['harness']);
    return GatewayHealth(
      version: _str(m['version']),
      hostname: _str(m['hostname']),
      harnessId: _str(h['id']),
      harnessName: _str(h['name']),
      capabilities: _strList(h['capabilities']),
      offlineHint: _str(h['offlineHint']),
    );
  }
}
