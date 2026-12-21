import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../saved_hosts.dart';
import '../theme.dart';
import 'access_pending_screen.dart';
import 'home_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.prefs,
    this.initialUrl,
    this.initialToken,
    this.initialError,
  });

  final SharedPreferences prefs;
  final String? initialUrl;
  final String? initialToken;
  final String? initialError;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final TextEditingController _urlCtrl;
  late final TextEditingController _tokenCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _nameCtrl;
  final _passwordFocus = FocusNode();
  final _tokenFocus = FocusNode();
  int _mode = 0; // 0 = request access with the password, 1 = master token
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  List<SavedHost> _hosts = [];

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: prettyBridgeAddress(widget.initialUrl ?? ''));
    _tokenCtrl = TextEditingController(text: widget.initialToken ?? '');
    _passwordCtrl = TextEditingController();
    _nameCtrl = TextEditingController(text: widget.prefs.getString('device_name') ?? '');
    _mode = (widget.initialToken ?? '').isNotEmpty ? 1 : 0;
    _error = widget.initialError;
    _hosts = HostStore.load(widget.prefs);
    if (_nameCtrl.text.isEmpty) _fillDeviceName();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _tokenCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _passwordFocus.dispose();
    _tokenFocus.dispose();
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
    });
    try {
      final req = await ApiClient.requestAccess(
        baseUrl: url,
        password: pw,
        deviceName: name,
        platform: Platform.isAndroid ? 'android' : Platform.operatingSystem,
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

  Future<void> _connectWithToken() async {
    FocusScope.of(context).unfocus();
    final url = _validatedBaseUrl();
    if (url.isEmpty) return;
    final token = _tokenCtrl.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'Enter the master token');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final client = ApiClient(baseUrl: url, token: token);
    try {
      final health = await client.health();
      List<String>? scopes;
      var isMaster = false;
      try {
        final me = await client.authMe();
        client.applyAccess(me);
        scopes = me.scopes;
        isMaster = me.isMaster;
      } catch (_) {
        // Older gateway: full access with the master token.
      }
      await ConnectionStore.save(
        widget.prefs,
        SavedConnection(
          baseUrl: client.baseUrl,
          token: token,
          hostname: health.hostname,
          scopes: scopes,
          isMaster: isMaster,
        ),
      );
      if (!mounted) return;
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

  /// Fills the address from a saved host and connects right away when the
  /// password / token is already typed; otherwise focuses the missing field.
  void _useHost(SavedHost h) {
    _urlCtrl.text = h.address;
    setState(() => _error = null);
    if (_mode == 0 && _passwordCtrl.text.trim().isNotEmpty) {
      _requestAccess();
    } else if (_mode == 1 && _tokenCtrl.text.trim().isNotEmpty) {
      _connectWithToken();
    } else {
      (_mode == 0 ? _passwordFocus : _tokenFocus).requestFocus();
    }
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
                        tooltip: 'Saved hosts',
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
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: BColor.accent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, size: 30, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'PocketHarness',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: BColor.text),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Your AI agent harness in your pocket',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: BColor.dim),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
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
                  _ModeSwitch(
                    mode: _mode,
                    enabled: !_busy,
                    onChanged: (m) => setState(() {
                      _mode = m;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 14),
                  if (_mode == 0) ...[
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
                    const SizedBox(height: 14),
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
                  ] else
                    TextField(
                      controller: _tokenCtrl,
                      focusNode: _tokenFocus,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _busy ? null : _connectWithToken(),
                      style: const TextStyle(fontSize: 14, fontFamily: 'monospace'),
                      decoration: const InputDecoration(
                        labelText: 'Master token',
                        hintText: 'from the gateway console',
                        prefixIcon: Icon(Icons.key_outlined),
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
                    onPressed: _busy ? null : (_mode == 0 ? _requestAccess : _connectWithToken),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(_mode == 0 ? 'Request access' : 'Connect'),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: BColor.panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BColor.border),
                    ),
                    child: _mode == 0
                        ? const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'How access works',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim),
                              ),
                              SizedBox(height: 6),
                              Text(
                                '1. On the PC set a remote-control password: node bridge/bridge.mjs --set-password '
                                '(or set it at http://127.0.0.1:8787/admin).\n'
                                '2. Tap “Request access” — the PC gets a pending request.\n'
                                '3. On the PC open http://127.0.0.1:8787/admin, choose permissions '
                                '(View / Control / Model), tick “Remember this device” and press Approve.\n'
                                '4. For access outside home Wi-Fi install Tailscale on the PC and phone (free).',
                                style: TextStyle(fontSize: 12.5, height: 1.5, color: BColor.muted),
                              ),
                            ],
                          )
                        : const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Master token',
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'The master token is printed by the gateway on the PC '
                                '(node bridge/bridge.mjs --print-token) and gives full access without approval.\n'
                                'For a phone it is better to use “Request access” with the remote-control password.',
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
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: BColor.accent, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Colors.white),
                  ),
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
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () {
                        _closeDrawer();
                        _addHostDialog();
                      },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add host'),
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

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.enabled, required this.onChanged});

  final int mode;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BColor.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _tab(
              index: 0,
              label: 'Request access',
              icon: Icons.lock_open_rounded,
            ),
          ),
          Expanded(
            child: _tab(
              index: 1,
              label: 'Access token',
              icon: Icons.key_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab({required int index, required String label, required IconData icon}) {
    final selected = mode == index;
    return Material(
      color: selected ? BColor.panelHi : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? () => onChanged(index) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? BColor.text : BColor.muted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? BColor.text : BColor.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
