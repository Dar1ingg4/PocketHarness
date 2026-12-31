import 'dart:io' show Platform;

import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_role.dart';
import '../app_settings.dart';
import '../device_identity.dart';
import '../discovery.dart';
import '../host_hub.dart';
import '../models.dart';
import '../platform_native.dart';
import '../qr_payload.dart';
import '../saved_hosts.dart';
import '../theme.dart';
import '../tls_pins.dart';
import '../update_center.dart';
import '../widgets/brand_logo.dart';
import '../widgets/thank_you_sheet.dart';
import '../widgets/update_dialog.dart';
import 'access_pending_screen.dart';
import 'host_root.dart';
import 'host_screen.dart';
import 'qr_scan_screen.dart';
import 'role_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.prefs,
    this.role = AppRole.user,
    this.initialUrl,
    this.initialError,
    this.initialNotice,
    this.initialNeedPassword = false,
  });

  final SharedPreferences prefs;

  /// Which role this phone is connecting for: the classic user (control a PC)
  /// or host (this phone will be controlled by the PC agent).
  final AppRole role;
  final String? initialUrl;
  final String? initialError;

  /// Neutral info shown above the Connect button (e.g. remote control was
  /// stopped on the PC: tap Connect to sign in again).
  final String? initialNotice;

  /// True when the PC said this device is not remembered (password required).
  final bool initialNeedPassword;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final TextEditingController _urlCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _nameCtrl;
  final _passwordFocus = FocusNode();

  /// True once the PC answered that it does not remember this device: the
  /// remote-control password field is shown and "Request access" is offered.
  bool _needsPassword = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _notice;
  List<SavedHost> _hosts = [];

  /// Gateway info fetched while probing the address (stable hostId + name).
  AuthInfo? _probeInfo;

  /// Payload of the pairing QR code (address + optional one-time code). The
  /// code replaces the remote-control password for a single access request.
  PairPayload? _pair;

  /// LAN discovery ("Find hosts on Wi-Fi").
  bool _discovering = false;
  List<DiscoveredHost> _found = const [];

  /// Current network kind + availability of the saved hosts (null = checking).
  String _netType = 'unknown';
  final Map<String, bool?> _hostUp = {};
  bool _probingHosts = false;
  StreamSubscription<String>? _netSub;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: prettyBridgeAddress(widget.initialUrl ?? ''));
    _passwordCtrl = TextEditingController();
    _nameCtrl = TextEditingController(text: widget.prefs.getString('device_name') ?? '');
    _needsPassword = widget.initialNeedPassword;
    _error = widget.initialError;
    _notice = widget.initialNotice;
    _hosts = HostStore.load(widget.prefs);
    if (_nameCtrl.text.isEmpty) _fillDeviceName();
    _initNet();
  }

  void _initNet() {
    NativePlatform.networkType().then((t) {
      if (!mounted) return;
      setState(() => _netType = t);
      _probeHosts();
    });
    _netSub = NativePlatform.networkChanges.listen((t) {
      if (!mounted) return;
      setState(() => _netType = t);
      _probeHosts();
    });
    _probeHosts();
  }

  /// Checks which saved PCs answer right now (short 2.5 s probe through every
  /// known address of the host: Wi-Fi and Tailscale).
  Future<void> _probeHosts() async {
    if (_probingHosts) return;
    _probingHosts = true;
    final hosts = List<SavedHost>.of(_hosts);
    if (mounted) {
      setState(() {
        for (final h in hosts) {
          _hostUp[h.id] = null;
        }
      });
    }
    await Future.wait(hosts.map((h) async {
      var up = false;
      for (final addr in HostAddressBook.probeAddresses(widget.prefs, h, _netType)) {
        final info = await ApiClient.authInfo(baseUrl: addr, timeout: const Duration(milliseconds: 2500));
        if (info != null) {
          up = true;
          break;
        }
      }
      if (mounted) setState(() => _hostUp[h.id] = up);
    }));
    _probingHosts = false;
  }

  @override
  void dispose() {
    _netSub?.cancel();
    _urlCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _fillDeviceName() async {
    String name = 'Android phone';
    try {
      if (Platform.isAndroid) {
        final a = await DeviceInfoPlugin().androidInfo;
        final m = '${a.manufacturer} ${a.model}'.trim();
        if (m.isNotEmpty) name = m;
      } else {
        name = Platform.localHostname;
      }
    } catch (_) {}
    if (mounted && _nameCtrl.text.isEmpty) _nameCtrl.text = name;
  }

  /// Validates the typed address and returns the full base URL, or '' on error.
  String _validatedBaseUrl() {
    final raw = _urlCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Enter the PC address (IP and port), e.g. 100.64.0.10:8787');
      return '';
    }
    final url = normalizeBridgeAddress(raw);
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      setState(() => _error = 'Enter a valid address, e.g. 100.64.0.10:8787');
      return '';
    }
    return url;
  }

  /// First step of every connection: ask the PC whether it remembers this
  /// device. A remembered device gets in without a password; otherwise the
  /// password field is shown.
  Future<void> _connect() async {
    FocusScope.of(context).unfocus();
    final url = _validatedBaseUrl();
    if (url.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final clientId = await DeviceIdentityStore.clientId(widget.prefs);
      // The gateway is identified by its stable hostId, so a phone remembered
      // through the Tailscale address is also recognised through Wi-Fi.
      final info = await ApiClient.authInfo(baseUrl: url);
      _probeInfo = info;
      final byUrl = DeviceIdentityStore.load(widget.prefs, url);
      final byHost = info != null && info.hostId.isNotEmpty ? DeviceIdentityStore.loadByHostId(widget.prefs, info.hostId) : null;
      final cred = byHost ?? byUrl;
      final res = await ApiClient.login(baseUrl: url, clientId: clientId, token: cred?.token);
      if (!mounted) return;
      if (res.status == 'approved' && res.token != null) {
        await _completeLogin(url, res);
        return;
      }
      setState(() {
        _busy = false;
        _needsPassword = true;
      });
      // A QR pairing code replaces the password: go straight to the request.
      if (_pair?.hasCode ?? false) {
        await _requestAccess();
      } else {
        _passwordFocus.requestFocus();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
      await _maybeTrustCertificate(url);
    }
  }

  /// HTTPS with a self-signed certificate: the handshake failed because the
  /// phone has not seen this PC's certificate yet (or it changed). Offers to
  /// trust the exact fingerprint (TOFU) and retries the sign-in.
  Future<void> _maybeTrustCertificate(String url) async {
    final origin = TlsTrust.originOf(url);
    if (origin.isEmpty) return;
    final observed = TlsTrust.instance.observed(origin) ?? '';
    if (observed.isEmpty) return;
    if (TlsTrust.instance.pinned(origin) == observed) return;
    if (!mounted) return;
    final fp = formatFingerprint(observed);
    final trust = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BColor.panel,
        title: const Text('Trust this certificate?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This PC answers over HTTPS with a certificate the phone has not seen before (usually self-signed). '
                'Compare the SHA-256 fingerprint with the one on the PC (printed at gateway startup), then trust it. '
                'The phone remembers this certificate and asks again if it ever changes.',
                style: TextStyle(fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text('SHA-256 fingerprint', style: TextStyle(fontSize: 12, color: BColor.muted)),
              const SizedBox(height: 4),
              SelectableText(
                fp,
                style: TextStyle(fontSize: 12.5, fontFamily: 'monospace', height: 1.35, color: BColor.text),
              ),
              const SizedBox(height: 8),
              Text(origin, style: TextStyle(fontSize: 12, color: BColor.dim, fontFamily: 'monospace')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Trust and connect')),
        ],
      ),
    );
    if (trust != true) return;
    await TlsTrust.instance.trust(origin, observed, widget.prefs);
    if (!mounted) return;
    await _connect();
  }

  /// Saves the connection + the device key for this host and opens Home.
  Future<void> _completeLogin(String url, AccessPollResult res) async {
    final token = res.token!;
    final name = _nameCtrl.text.trim().isEmpty ? 'Android phone' : _nameCtrl.text.trim();
    final client = ApiClient(baseUrl: url, token: token, scopes: res.scopes, isMaster: false);
    try {
      final health = await client.health();
      try {
        client.applyAccess(await client.authMe());
      } catch (_) {}
      await widget.prefs.setString('device_name', name);
      await ConnectionStore.save(
        widget.prefs,
        SavedConnection(
          baseUrl: client.baseUrl,
          token: token,
          hostname: health.hostname,
          scopes: res.scopes,
          deviceName: name,
          isMaster: false,
        ),
      );
      final info = _probeInfo ?? await ApiClient.authInfo(baseUrl: url);
      await DeviceIdentityStore.save(widget.prefs, client.baseUrl, deviceId: res.deviceId, token: token, hostId: info?.hostId);
      final hostId = info?.hostId ?? '';
      if (hostId.isNotEmpty) {
        final net = await NativePlatform.networkType();
        await HostAddressBook.remember(widget.prefs, hostId, client.baseUrl, net);
        await HostStore.setHostId(widget.prefs, client.baseUrl, hostId);
      }
      await StopHoldStore.clear(widget.prefs, client.baseUrl);
      if (!mounted) {
        client.close();
        return;
      }
      if (widget.role == AppRole.host) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HostScreen(client: client, prefs: widget.prefs, hostname: health.hostname),
          ),
        );
        return;
      }
      // Multi-host: every signed-in PC is kept by the hub (previous ones stay
      // connected in the background), and HostRoot shows the active one.
      HostHub.instance.register(
        client: client,
        prefs: widget.prefs,
        hostname: health.hostname,
        hostId: hostId,
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HostRoot(prefs: widget.prefs)),
        (_) => false,
      );
    } catch (e) {
      client.close();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _requestAccess() async {
    FocusScope.of(context).unfocus();
    final url = _validatedBaseUrl();
    if (url.isEmpty) return;
    final pw = _passwordCtrl.text;
    final name = _nameCtrl.text.trim().isEmpty ? 'Android phone' : _nameCtrl.text.trim();
    final pairCode = _pair?.hasCode == true ? _pair!.code : null;
    if (pairCode == null && pw.isEmpty) {
      setState(() => _error = 'Enter the remote-control password');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final clientId = await DeviceIdentityStore.clientId(widget.prefs);
      final req = await ApiClient.requestAccess(
        baseUrl: url,
        password: pw,
        pairCode: pairCode,
        deviceName: name,
        platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
        clientId: clientId,
        want: widget.role == AppRole.host ? 'host' : null,
      );
      await widget.prefs.setString('device_name', name);
      if (!mounted) return;
      setState(() {
        _busy = false;
        // The pairing code is single-use: it was consumed by the PC.
        if (pairCode != null) _pair = null;
      });
      final result = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => AccessPendingScreen(
            prefs: widget.prefs,
            baseUrl: url,
            request: req,
            deviceName: name,
            role: widget.role,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null && result.isNotEmpty) setState(() => _error = result);
    } catch (e) {
      if (!mounted) return;
      final expired = e is ApiException && e.code == 'bad_pair_code';
      setState(() {
        _busy = false;
        // Wrong/expired QR code: drop it so the password field appears.
        if (expired) _pair = null;
        _error = e.toString();
      });
      await _maybeTrustCertificate(url);
    }
  }

  // ---- QR pairing + LAN discovery -------------------------------------------

  Future<void> _scanQr() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    final res = await Navigator.of(context).push<PairPayload>(
      MaterialPageRoute(builder: (_) => const QrScanScreen()),
    );
    if (res == null || !mounted) return;
    setState(() {
      _urlCtrl.text = res.address;
      _pair = res;
      _needsPassword = false;
      _error = null;
      _notice = null;
      _found = const [];
    });
    await _connect();
  }

  Future<void> _findHosts() async {
    if (_busy || _discovering) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _discovering = true;
      _found = const [];
      _error = null;
    });
    final hosts = await discoverPocketHarnessHosts();
    if (!mounted) return;
    setState(() {
      _discovering = false;
      _found = hosts;
    });
    if (hosts.isEmpty) {
      setState(() => _notice =
          'No PocketHarness PCs found on this Wi-Fi. Check that the phone and the PC are on the same network and the gateway is running.');
    }
  }

  void _connectFound(DiscoveredHost h) {
    setState(() {
      _urlCtrl.text = prettyBridgeAddress(h.appAddress);
      _pair = null;
      _needsPassword = false;
      _error = null;
      _notice = null;
      _found = const [];
    });
    _connect();
  }

  Future<void> _saveFound(DiscoveredHost h) async {
    final list = await HostStore.add(
      widget.prefs,
      SavedHost(name: h.name, address: prettyBridgeAddress(h.appAddress)),
    );
    if (!mounted) return;
    setState(() => _hosts = list);
    _toast('Saved “${h.name.isNotEmpty ? h.name : h.address}” to Quick connect');
    _probeHosts();
  }

  void _toast(String text) {
    if (!mounted) return;
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text(text)));
  }

  // ---- Quick connect hosts --------------------------------------------------

  Future<void> _addHostDialog({String? address}) async {
    final prefill = splitHostPort(address ?? _urlCtrl.text);
    final saved = await showDialog<SavedHost>(
      context: context,
      builder: (_) => _HostEditorDialog(
        initialName: '',
        initialHost: prefill.host,
        initialPort: prefill.port,
      ),
    );
    if (saved == null || !mounted) return;
    final list = await HostStore.add(widget.prefs, saved);
    if (!mounted) return;
    setState(() => _hosts = list);
    _probeHosts();
  }

  Future<void> _removeHost(SavedHost h) async {
    final list = await HostStore.remove(widget.prefs, h.id);
    if (!mounted) return;
    setState(() {
      _hosts = list;
      _hostUp.remove(h.id);
    });
  }

  /// Fills the address from a saved host and immediately asks the PC whether
  /// it remembers this device (remembered -> straight in, no password).
  /// The address is picked for the current network: Wi-Fi at home, Tailscale
  /// on mobile data (both addresses are remembered per PC).
  Future<void> _useHost(SavedHost h) async {
    var net = _netType;
    if (net == 'unknown') net = await NativePlatform.networkType();
    final addr = HostAddressBook.pick(widget.prefs, h, net);
    _urlCtrl.text = addr;
    if (!mounted) return;
    setState(() {
      _netType = net;
      _error = null;
      _needsPassword = false;
      _pair = null;
      _found = const [];
    });
    _connect();
  }

  void _closeDrawer() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState!.closeDrawer();
    }
  }

  Future<void> _openRoleScreen() async {
    _closeDrawer();
    if (_busy) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RoleScreen(prefs: widget.prefs)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildHostsDrawer(context),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
      onDrawerChanged: (open) {
        // Opening the swipe menu: light the "Update available" row right away
        // from the cache and refresh a stale answer silently.
        if (open) unawaited(UpdateCenter.instance.refreshIfStale(widget.prefs));
      },
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: tr(context, 'Menu'),
                        icon: Icon(Icons.menu_rounded, color: BColor.dim),
                        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                      ),
                      const Spacer(),
                      if (_hosts.isNotEmpty)
                        Text(
                          '${_hosts.length} saved ${_hosts.length == 1 ? 'host' : 'hosts'}',
                          style: TextStyle(fontSize: 12, color: BColor.muted),
                        ),
                    ],
                  ),
                  const Center(child: BrandWideLogo(height: 108)),
                  const SizedBox(height: 8),
                  if (widget.role == AppRole.host) ...[
                    const SizedBox(height: 4),
                    Container(
                      key: const Key('connect-host-banner'),
                      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                      decoration: BoxDecoration(
                        color: BColor.accentSoft,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: BColor.accent.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.screen_share_rounded, size: 18, color: BColor.accent),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Phone host mode',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: BColor.text),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'This phone will be controlled by the PC agent after you connect.',
                                  style: TextStyle(fontSize: 11.5, height: 1.35, color: BColor.dim),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _busy ? null : _openRoleScreen,
                            child: const Text('Change'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Text(
                    'Your AI agent harness in your pocket',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: BColor.dim),
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_needsPassword || _error != null || _notice != null || _pair != null) {
                        setState(() {
                          _needsPassword = false;
                          _error = null;
                          _notice = null;
                          _pair = null;
                        });
                      }
                    },
                    style: const TextStyle(fontSize: 15),
                    decoration: InputDecoration(
                      labelText: tr(context, 'PC address'),
                      hintText: '100.64.0.10:8787',
                      prefixIcon: const Icon(Icons.lan_outlined),
                      helperText: tr(context, 'IP or host:port — no http:// needed.'),
                      helperStyle: TextStyle(color: BColor.muted, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildScanRow(context),
                  if (_pair != null) _buildPairBanner(),
                  if (_found.isNotEmpty) _buildFoundHosts(),
                  const SizedBox(height: 6),
                  _buildQuickConnect(context),
                  const SizedBox(height: 14),
                  if (_needsPassword && !(_pair?.hasCode ?? false)) ...[
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: BColor.panel,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BColor.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(Icons.lock_outline_rounded, size: 16, color: BColor.amber),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'The PC does not remember this device yet. Enter the remote-control password set on the PC to send an access request.',
                              style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordCtrl,
                      focusNode: _passwordFocus,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(fontSize: 15),
                      decoration: InputDecoration(
                        labelText: tr(context, 'Remote-control password'),
                        hintText: tr(context, 'set on the PC'),
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: tr(context, _obscure ? 'Show password' : 'Hide password'),
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _busy ? null : _requestAccess(),
                      style: const TextStyle(fontSize: 15),
                      decoration: InputDecoration(
                        labelText: tr(context, 'Device name'),
                        hintText: 'Pixel 8',
                        prefixIcon: const Icon(Icons.phone_android_rounded),
                        helperText: tr(context, 'Shown on the PC in the approval request'),
                        helperStyle: TextStyle(color: BColor.muted, fontSize: 12),
                      ),
                    ),
                  ],
                  if (_notice != null && _error == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: BColor.amber.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: BColor.amber.withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.info_outline_rounded, size: 16, color: BColor.amber),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _notice!,
                                style: TextStyle(fontSize: 13, height: 1.35, color: BColor.amber),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: BColor.redSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: BColor.red.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.error_outline_rounded, size: 16, color: BColor.red),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(fontSize: 13, height: 1.35, color: BColor.errorText),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : (_needsPassword ? _requestAccess : _connect),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(_needsPassword ? 'Request access' : 'Connect'),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: BColor.panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BColor.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How access works',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim),
                        ),
                        SizedBox(height: 6),
                        Text(
                          '1. Enter the PC address and tap Connect — or tap Scan QR code and scan the pairing QR shown on the PC (http://127.0.0.1:8787/pair). The QR carries a one-time code that works instead of the password.\n'
                          '2. If the PC remembers this device, you are in — no password needed.\n'
                          '3. Otherwise enter the remote-control password (set on the PC: '
                          'node bridge/bridge.mjs --set-password).\n'
                          '4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. '
                          'With “Remember this device” ticked the phone connects without a password next time.\n'
                          '5. Find hosts on Wi-Fi discovers PocketHarness PCs in your local network. For access outside home Wi-Fi install Tailscale on the PC and phone (free).',
                          style: TextStyle(fontSize: 12.5, height: 1.5, color: BColor.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScanRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('connect-scan-qr'),
              onPressed: _busy ? null : _scanQr,
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
              label: const Text('Scan QR code'),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('connect-find-hosts'),
              onPressed: _busy || _discovering ? null : _findHosts,
              icon: _discovering
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2, color: BColor.dim),
                    )
                  : const Icon(Icons.wifi_find_rounded, size: 18),
              label: Text(_discovering ? 'Searching…' : 'Find hosts on Wi-Fi'),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPairBanner() {
    final pair = _pair!;
    final text = pair.hasCode
        ? 'Pairing code ${pair.code} from the QR will be used instead of the password'
        : 'Address from the QR code${pair.name.isNotEmpty ? ' (${pair.name})' : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 6, 4, 6),
        decoration: BoxDecoration(
          color: BColor.green.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: BColor.green.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(Icons.qr_code_2_rounded, size: 16, color: BColor.green),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
              ),
            ),
            IconButton(
              tooltip: tr(context, 'Forget the QR code'),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: Icon(Icons.close_rounded, size: 16, color: BColor.muted),
              onPressed: _busy ? null : () => setState(() => _pair = null),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoundHosts() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: BColor.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: BColor.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 4),
              child: Row(
                children: [
                  Icon(Icons.wifi_rounded, size: 15, color: BColor.green),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Found on this network (${_found.length})',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: BColor.dim),
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Close'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                    icon: Icon(Icons.close_rounded, size: 16, color: BColor.muted),
                    onPressed: () => setState(() => _found = const []),
                  ),
                ],
              ),
            ),
            for (final h in _found)
              ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                leading: Icon(Icons.dns_outlined, size: 20, color: BColor.dim),
                title: Text(h.label, style: TextStyle(fontSize: 14, color: BColor.text)),
                subtitle: Text(
                  h.detail,
                  style: TextStyle(fontSize: 11.5, color: BColor.dim, fontFamily: 'monospace'),
                ),
                trailing: IconButton(
                  tooltip: tr(context, 'Save to Quick connect'),
                  icon: Icon(Icons.add_circle_outline_rounded, size: 20, color: BColor.dim),
                  onPressed: _busy ? null : () => _saveFound(h),
                ),
                onTap: _busy ? null : () => _connectFound(h),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickConnect(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.bolt_rounded, size: 16, color: BColor.amber),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Quick connect',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim),
              ),
            ),
            TextButton.icon(
              onPressed: _busy ? null : () => _addHostDialog(),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add host'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        if (_hosts.isEmpty)
          Padding(
            padding: EdgeInsets.only(left: 20, top: 2, bottom: 2),
            child: Text(
              'No saved hosts yet. Type an address above and tap “Add host”.',
              style: TextStyle(fontSize: 12, color: BColor.muted),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final h in _hosts)
                InputChip(
                  avatar: Icon(
                    Icons.circle,
                    size: 10,
                    color: _hostUp[h.id] == true
                        ? BColor.green
                        : (_hostUp[h.id] == false ? BColor.red : BColor.muted),
                  ),
                  label: Text(h.label, style: const TextStyle(fontSize: 12.5)),
                  tooltip: '${HostAddressBook.pick(widget.prefs, h, _netType)}\n'
                      '${_hostUp[h.id] == true ? 'Online' : (_hostUp[h.id] == false ? 'Offline' : 'Checking…')}',
                  onPressed: _busy ? null : () => _useHost(h),
                  onDeleted: _busy ? null : () => _removeHost(h),
                  deleteButtonTooltipMessage: 'Remove from quick connect',
                  visualDensity: VisualDensity.compact,
                  backgroundColor: BColor.panel,
                  side: BorderSide(color: BColor.border),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildHostsDrawer(BuildContext context) {
    return Drawer(
      backgroundColor: BColor.panel,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              child: Row(
                children: [
                  const BrandLogo(size: 34, radius: 9),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PocketHarness',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: BColor.text),
                        ),
                        Text(
                          'Quick connect',
                          style: TextStyle(fontSize: 12, color: BColor.dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: BColor.border),
            Expanded(
              child: _hosts.isEmpty
                  ? Padding(
                      padding: EdgeInsets.all(18),
                      child: Text(
                        'Saved hosts will appear here. Add the PC address you connect to most often for one-tap access.',
                        style: TextStyle(fontSize: 13, height: 1.45, color: BColor.dim),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      children: [
                        for (final h in _hosts)
                          ListTile(
                            leading: Icon(
                              Icons.circle,
                              size: 12,
                              color: _hostUp[h.id] == true
                                  ? BColor.green
                                  : (_hostUp[h.id] == false ? BColor.red : BColor.muted),
                            ),
                            title: Text(h.label, style: TextStyle(fontSize: 14.5, color: BColor.text)),
                            subtitle: Text(
                              '${HostAddressBook.pick(widget.prefs, h, _netType)}\n'
                              '${_hostUp[h.id] == true ? 'Online' : (_hostUp[h.id] == false ? 'Offline' : 'Checking…')} · '
                              '${_netType == 'wifi' ? 'Wi-Fi' : (_netType == 'mobile' ? 'mobile data' : _netType)}',
                              style: TextStyle(fontSize: 12, color: BColor.dim, fontFamily: 'monospace'),
                            ),
                            trailing: IconButton(
                              tooltip: tr(context, 'Remove'),
                              icon: Icon(Icons.delete_outline_rounded, size: 19, color: BColor.muted),
                              onPressed: _busy ? null : () => _removeHost(h),
                            ),
                            onTap: _busy
                                ? null
                                : () {
                                    _closeDrawer();
                                    _useHost(h);
                                  },
                          ),
                      ],
                    ),
            ),
            Divider(height: 1, color: BColor.border),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () {
                            _closeDrawer();
                            _addHostDialog();
                          },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add host'),
                  ),
                  const SizedBox(height: 8),
                  ListenableBuilder(
                    listenable: UpdateCenter.instance,
                    // Keep `context` from _buildHostsDrawer (the screen's State
                    // context): the builder's own context is unmounted once the
                    // drawer closes, which silently cancelled runUpdateCheck.
                    builder: (drawerContext, _) {
                      final hasUpdate = UpdateCenter.instance.hasUpdate;
                      return OutlinedButton.icon(
                        key: const Key('connect-check-updates'),
                        onPressed: _busy
                            ? null
                            : () {
                                _closeDrawer();
                                runUpdateCheck(context, widget.prefs);
                              },
                        style: hasUpdate
                            ? OutlinedButton.styleFrom(
                                foregroundColor: BColor.accent,
                                side: BorderSide(color: BColor.accent.withValues(alpha: 0.7)),
                              )
                            : null,
                        icon: Icon(
                          hasUpdate ? Icons.system_update_rounded : Icons.system_update_outlined,
                          size: 18,
                        ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                hasUpdate ? 'Update available' : 'Check for updates',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (hasUpdate) ...[
                              const SizedBox(width: 6),
                              Container(
                                key: const Key('connect-update-dot'),
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: BColor.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('connect-change-role'),
                    onPressed: _busy ? null : _openRoleScreen,
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: const Text('Change role'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('connect-thank-you'),
                    onPressed: _busy
                        ? null
                        : () {
                            _closeDrawer();
                            showThankYouSheet(context);
                          },
                    icon: const Icon(Icons.favorite_outline_rounded, size: 18),
                    label: const Text('Thank the author'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog that adds (or edits) a quick-connect host: optional name, IP/host, port.
class _HostEditorDialog extends StatefulWidget {
  const _HostEditorDialog({
    required this.initialName,
    required this.initialHost,
    required this.initialPort,
  });

  final String initialName;
  final String initialHost;
  final String initialPort;

  @override
  State<_HostEditorDialog> createState() => _HostEditorDialogState();
}

class _HostEditorDialogState extends State<_HostEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _hostCtrl;
  late final TextEditingController _portCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _hostCtrl = TextEditingController(text: widget.initialHost);
    _portCtrl = TextEditingController(text: widget.initialPort);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final host = _hostCtrl.text.trim();
    final port = _portCtrl.text.trim().isEmpty ? '$kDefaultBridgePort' : _portCtrl.text.trim();
    if (host.isEmpty) {
      setState(() => _error = 'Enter the IP address or host name');
      return;
    }
    final p = int.tryParse(port);
    if (p == null || p < 1 || p > 65535) {
      setState(() => _error = 'Port must be a number from 1 to 65535');
      return;
    }
    final cleanHost = host.contains('://') ? (Uri.tryParse(host)?.host ?? host) : host;
    Navigator.of(context).pop(SavedHost(name: _nameCtrl.text.trim(), address: joinHostPort(cleanHost, port)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BColor.panel,
      title: const Text('Add host', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _hostCtrl,
              autofocus: true,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: tr(context, 'IP address or host'),
                hintText: '100.64.0.10',
                prefixIcon: const Icon(Icons.lan_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _portCtrl,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: tr(context, 'Port'),
                hintText: '8787',
                prefixIcon: const Icon(Icons.numbers_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: tr(context, 'Name (optional)'),
                hintText: tr(context, 'Home PC'),
                prefixIcon: const Icon(Icons.label_outline_rounded),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(fontSize: 12.5, color: BColor.errorText)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

