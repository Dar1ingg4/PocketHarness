import 'dart:async';

import 'package:flutter/material.dart' show ChangeNotifier, GlobalKey, MaterialPageRoute, NavigatorState;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'notification_center.dart';
import 'screens/host_root.dart';

/// One signed-in PC kept alive by [HostHub].
///
/// Switching to another host only changes which [HubHost] is on screen: the
/// client, its live-events stream and the notification center of the previous
/// PC keep running in the background, so alerts and the "Connected to PC"
/// service still work for every connected machine.
class HubHost {
  HubHost({required this.client, required this.prefs, required this.hostname, this.hostId = ''});

  final ApiClient client;
  final SharedPreferences prefs;
  String hostname;

  /// Stable id of the PC (`/api/auth/info`): lets saved hosts match this
  /// connection even when it uses the PC's other address (Wi-Fi vs Tailscale).
  final String hostId;

  /// Notification center owned by the hub (created when the host's Home
  /// mounts and kept until the host is disconnected).
  NotificationCenter? center;
  StreamSubscription<SessionRef>? _openSub;

  String get baseUrl => client.baseUrl;

  String get displayName {
    final h = hostname.trim();
    if (h.isNotEmpty) return h;
    final parsed = Uri.tryParse(baseUrl)?.host ?? '';
    return parsed.isNotEmpty ? parsed : baseUrl;
  }
}

/// Multi-host manager: remembers every signed-in PC, tracks the active one
/// and routes notification taps to the right host.
class HostHub extends ChangeNotifier {
  HostHub._();

  static final HostHub instance = HostHub._();

  /// Attached to `MaterialApp.navigatorKey`; the hub uses it to show a host's
  /// chat list when a notification of a background PC is tapped.
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  final List<HubHost> _hosts = [];
  HubHost? _active;
  final Map<String, SessionRef> _pendingOpen = {};
  final Map<String, Future<void> Function(SessionRef)> _homeOpen = {};

  List<HubHost> get hosts => List.unmodifiable(_hosts);
  HubHost? get active => _active;

  static String _key(String url) => url.trim().replaceAll(RegExp(r'/+$'), '').toLowerCase();

  HubHost? hostFor(String baseUrl, {String hostId = ''}) {
    final k = _key(baseUrl);
    if (k.isNotEmpty) {
      for (final h in _hosts) {
        if (_key(h.baseUrl) == k) return h;
      }
    }
    final id = hostId.trim();
    if (id.isNotEmpty) {
      for (final h in _hosts) {
        if (h.hostId == id) return h;
      }
    }
    return null;
  }

  HubHost? hostForClient(ApiClient client) {
    for (final h in _hosts) {
      if (identical(h.client, client)) return h;
    }
    return null;
  }

  bool isConnected(String baseUrl, {String hostId = ''}) => hostFor(baseUrl, hostId: hostId) != null;

  bool isActive(String baseUrl, {String hostId = ''}) {
    final h = hostFor(baseUrl, hostId: hostId);
    return h != null && identical(h, _active);
  }

  /// Adds a freshly signed-in PC (or refreshes it when the same address signs
  /// in again — the old connection is closed and replaced).
  HubHost register({
    required ApiClient client,
    required SharedPreferences prefs,
    required String hostname,
    String hostId = '',
    bool makeActive = true,
  }) {
    final byClient = hostForClient(client);
    final existing = byClient ?? hostFor(client.baseUrl);
    if (existing != null && identical(existing.client, client)) {
      existing.hostname = hostname;
      if (makeActive && !identical(_active, existing)) {
        _active = existing;
        notifyListeners();
      }
      return existing;
    }
    if (existing != null) _drop(existing);
    final host = HubHost(client: client, prefs: prefs, hostname: hostname, hostId: hostId);
    _hosts.add(host);
    if (makeActive) _active = host;
    notifyListeners();
    return host;
  }

  void _drop(HubHost host) {
    _hosts.remove(host);
    final k = _key(host.baseUrl);
    _pendingOpen.remove(k);
    _homeOpen.remove(k);
    host._openSub?.cancel();
    host._openSub = null;
    final c = host.center;
    host.center = null;
    if (c != null) c.dispose();
    host.client.close();
    if (identical(_active, host)) _active = _hosts.isEmpty ? null : _hosts.last;
  }

  /// Disconnects a host: closes its client and notification center. Returns
  /// true when the host was managed by the hub.
  bool remove(String baseUrl) {
    final host = hostFor(baseUrl);
    if (host == null) return false;
    final wasActive = identical(_active, host);
    _drop(host);
    if (wasActive) _active = null;
    notifyListeners();
    return true;
  }

  /// Creates and starts the notification center of [host] (once).
  NotificationCenter ensureCenter(HubHost host) {
    final existing = host.center;
    if (existing != null) return existing;
    final center = NotificationCenter(client: host.client, prefs: host.prefs, hostname: host.displayName);
    host.center = center;
    host._openSub = center.openRequests.listen((ref) => _onOpenRequest(host, ref));
    unawaited(center.start());
    return center;
  }

  /// HomeScreen registers its notification-open handler here once it mounts.
  /// Returns the hub host when [client] is managed by the hub (multi-host
  /// mode); null means a standalone screen that owns its own center (tests).
  HubHost? attachHome(ApiClient client, Future<void> Function(SessionRef) onOpen) {
    final host = hostForClient(client);
    if (host == null) return null;
    _homeOpen[_key(host.baseUrl)] = onOpen;
    ensureCenter(host);
    return host;
  }

  void detachHome(ApiClient client, Future<void> Function(SessionRef) onOpen) {
    final host = hostForClient(client);
    if (host == null) return;
    final k = _key(host.baseUrl);
    if (_homeOpen[k] == onOpen) _homeOpen.remove(k);
  }

  void _onOpenRequest(HubHost host, SessionRef ref) {
    if (!_hosts.contains(host)) return;
    final k = _key(host.baseUrl);
    final open = _homeOpen[k];
    if (open != null && identical(_active, host)) {
      unawaited(open(ref));
      return;
    }
    _pendingOpen[k] = ref;
    if (!identical(_active, host)) activate(host.baseUrl);
  }

  /// The session a background notification asked to open, consumed by the
  /// Home of that host once it mounts.
  SessionRef? takePendingOpen(String baseUrl) => _pendingOpen.remove(_key(baseUrl));

  /// Makes [baseUrl] the active host and shows its chat list.
  void activate(String baseUrl, {bool navigate = true}) {
    final host = hostFor(baseUrl);
    if (host == null) return;
    final changed = !identical(_active, host);
    _active = host;
    if (changed) notifyListeners();
    if (navigate) _showHostHome(host);
  }

  void _showHostHome(HubHost host) {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => HostRoot(prefs: host.prefs)),
      (_) => false,
    );
  }
}
