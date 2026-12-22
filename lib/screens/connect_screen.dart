import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_settings.dart';
import '../device_identity.dart';
import '../models.dart';
import '../saved_hosts.dart';
import '../theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/update_dialog.dart';
import 'access_pending_screen.dart';
import 'home_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.prefs,
    this.initialUrl,
    this.initialError,
    this.initialNotice,
    this.initialNeedPassword = false,
  });

  final SharedPreferences prefs;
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
  }

  @override
  void dispose() {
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
      final cred = DeviceIdentityStore.load(widget.prefs, url);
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
      _passwordFocus.requestFocus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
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
      await DeviceIdentityStore.save(widget.prefs, client.baseUrl, deviceId: res.deviceId, token: token);
      await StopHoldStore.clear(widget.prefs, client.baseUrl);
      if (!mounted) {
        client.close();
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => HomeScreen(client: client, prefs: widget.prefs, hostname: health.hostname),
        ),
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
    if (pw.isEmpty) {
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
        deviceName: name,
        platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
        clientId: clientId,
      );
      await widget.prefs.setString('device_name', name);
      if (!mounted) return;
      setState(() => _busy = false);
      final result = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => AccessPendingScreen(
            prefs: widget.prefs,
            baseUrl: url,
            request: req,
            deviceName: name,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null && result.isNotEmpty) setState(() => _error = result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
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
  }

  Future<void> _removeHost(SavedHost h) async {
    final list = await HostStore.remove(widget.prefs, h.id);
    if (!mounted) return;
    setState(() => _hosts = list);
  }

  /// Fills the address from a saved host and immediately asks the PC whether
  /// it remembers this device (remembered -> straight in, no password).
  void _useHost(SavedHost h) {
    _urlCtrl.text = h.address;
    setState(() {
      _error = null;
      _needsPassword = false;
    });
    _connect();
  }

  void _closeDrawer() {
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState!.closeDrawer();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildHostsDrawer(context),
      // Android gesture navigation owns the innermost ~20dp from the edge, so
      // widen the drag zone past it to keep swipe-to-open working.
      drawerEdgeDragWidth: 64,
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
                        tooltip: 'Menu',
                        icon: const Icon(Icons.menu_rounded, color: BColor.dim),
                        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                      ),
                      const Spacer(),
                      if (_hosts.isNotEmpty)
                        Text(
                          '${_hosts.length} saved ${_hosts.length == 1 ? 'host' : 'hosts'}',
                          style: const TextStyle(fontSize: 12, color: BColor.muted),
                        ),
                    ],
                  ),
                  const Center(child: BrandWideLogo(height: 108)),
                  const SizedBox(height: 8),
                  const Text(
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
                      if (_needsPassword || _error != null || _notice != null) {
                        setState(() {
                          _needsPassword = false;
                          _error = null;
                          _notice = null;
                        });
                      }
                    },
                    style: const TextStyle(fontSize: 15),
                    decoration: const InputDecoration(
                      labelText: 'PC address',
                      hintText: '100.64.0.10:8787',
                      prefixIcon: Icon(Icons.lan_outlined),
                      helperText: 'IP or host:port — no http:// needed.',
                      helperStyle: TextStyle(color: BColor.muted, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildQuickConnect(context),
                  const SizedBox(height: 14),
                  if (_needsPassword) ...[
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: BColor.panel,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BColor.border),
                      ),
                      child: const Row(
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
                        labelText: 'Remote-control password',
                        hintText: 'set on the PC',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Show password' : 'Hide password',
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
                      decoration: const InputDecoration(
                        labelText: 'Device name',
                        hintText: 'Pixel 8',
                        prefixIcon: Icon(Icons.phone_android_rounded),
                        helperText: 'Shown on the PC in the approval request',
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
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.info_outline_rounded, size: 16, color: BColor.amber),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _notice!,
                                style: const TextStyle(fontSize: 13, height: 1.35, color: BColor.amber),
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
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.error_outline_rounded, size: 16, color: BColor.red),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(fontSize: 13, height: 1.35, color: Color(0xFFFFB3B5)),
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
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'How access works',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim),
                        ),
                        SizedBox(height: 6),
                        Text(
                          '1. Enter the PC address and tap Connect.\n'
                          '2. If the PC remembers this device, you are in — no password needed.\n'
                          '3. Otherwise enter the remote-control password (set on the PC: '
                          'node bridge/bridge.mjs --set-password).\n'
                          '4. On the PC open http://127.0.0.1:8787/admin, choose permissions and press Approve. '
                          'With “Remember this device” ticked the phone connects without a password next time.\n'
                          '5. For access outside home Wi-Fi install Tailscale on the PC and phone (free).',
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

  Widget _buildQuickConnect(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.bolt_rounded, size: 16, color: BColor.amber),
            const SizedBox(width: 4),
            const Text(
              'Quick connect',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim),
            ),
            const Spacer(),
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
          const Padding(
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
                  avatar: const Icon(Icons.dns_outlined, size: 16, color: BColor.dim),
                  label: Text(h.label, style: const TextStyle(fontSize: 12.5)),
                  tooltip: h.baseUrl,
                  onPressed: _busy ? null : () => _useHost(h),
                  onDeleted: _busy ? null : () => _removeHost(h),
                  deleteButtonTooltipMessage: 'Remove from quick connect',
                  visualDensity: VisualDensity.compact,
                  backgroundColor: BColor.panel,
                  side: const BorderSide(color: BColor.border),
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
                  const Expanded(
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
            const Divider(height: 1, color: BColor.border),
            Expanded(
              child: _hosts.isEmpty
                  ? const Padding(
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
                            leading: const Icon(Icons.dns_outlined, color: BColor.dim),
                            title: Text(h.label, style: const TextStyle(fontSize: 14.5, color: BColor.text)),
                            subtitle: Text(
                              h.address,
                              style: const TextStyle(fontSize: 12, color: BColor.dim, fontFamily: 'monospace'),
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove',
                              icon: const Icon(Icons.delete_outline_rounded, size: 19, color: BColor.muted),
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
            const Divider(height: 1, color: BColor.border),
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
                  OutlinedButton.icon(
                    key: const Key('connect-check-updates'),
                    onPressed: _busy
                        ? null
                        : () {
                            _closeDrawer();
                            runUpdateCheck(context, widget.prefs);
                          },
                    icon: const Icon(Icons.system_update_outlined, size: 18),
                    label: const Text('Check for updates'),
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
              decoration: const InputDecoration(
                labelText: 'IP address or host',
                hintText: '100.64.0.10',
                prefixIcon: Icon(Icons.lan_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _portCtrl,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Port',
                hintText: '8787',
                prefixIcon: Icon(Icons.numbers_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'Home PC',
                prefixIcon: Icon(Icons.label_outline_rounded),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: Color(0xFFFFB3B5))),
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

