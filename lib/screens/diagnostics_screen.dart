import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/l10n_text.dart';

import '../api.dart';
import '../events.dart';
import '../models.dart';
import '../platform_native.dart';
import '../theme.dart';

/// "Connection diagnostics": what the phone sees about the link to the PC —
/// address, network kind, gateway latency and version, harness capabilities,
/// device permissions and the live-events state.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, required this.client, required this.prefs});

  final ApiClient client;
  final SharedPreferences prefs;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  bool _checking = false;
  HealthInfo? _health;
  AuthInfo? _info;
  String? _error;
  int? _latencyMs;
  String _network = '…';
  DateTime? _checkedAt;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    _network = await NativePlatform.networkType();
    final sw = Stopwatch()..start();
    HealthInfo? health;
    String? error;
    try {
      health = await widget.client.health();
    } catch (e) {
      error = e.toString();
    }
    sw.stop();
    AuthInfo? info;
    try {
      info = await ApiClient.authInfo(baseUrl: widget.client.baseUrl);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _checking = false;
      _health = health ?? _health;
      _info = info ?? _info;
      _error = error;
      _latencyMs = error == null ? sw.elapsedMilliseconds : null;
      _checkedAt = DateTime.now();
    });
  }

  Future<void> _copyReport() async {
    final b = StringBuffer()
      ..writeln('PocketHarness diagnostics')
      ..writeln('Address: ${widget.client.baseUrl}')
      ..writeln('Network: $_network')
      ..writeln('SSE: ${widget.client.events.state.value.name}')
      ..writeln('Latency: ${_latencyMs == null ? '—' : '$_latencyMs ms'}')
      ..writeln('Gateway version: ${_health?.version ?? _info?.version ?? 'unknown'}')
      ..writeln('Hostname: ${_health?.hostname ?? _info?.hostname ?? 'unknown'}')
      ..writeln('Host ID: ${_info?.hostId ?? 'unknown'}')
      ..writeln('Harness: ${widget.client.harnessName} (${widget.client.harnessId})')
      ..writeln('Capabilities: ${_health?.capabilities.join(', ') ?? 'unknown'}')
      ..writeln('Device scopes: ${widget.client.scopes.join(', ')}')
      ..writeln('Master token: ${widget.client.isMaster}')
      ..writeln('Error: ${_error ?? 'none'}');
    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Diagnostics copied')));
  }

  @override
  Widget build(BuildContext context) {
    final h = _health;
    final info = _info;
    final sse = widget.client.events.state.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Connection diagnostics'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: tr(context, 'Copy'),
            icon: const Icon(Icons.copy_rounded, size: 19),
            onPressed: _copyReport,
          ),
          IconButton(
            tooltip: tr(context, 'Refresh'),
            icon: _checking
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded),
            onPressed: _checking ? null : _check,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
        children: [
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BColor.red.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BColor.red.withValues(alpha: 0.5)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 18, color: BColor.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Gateway is not answering: $_error',
                      style: TextStyle(fontSize: 12.5, color: BColor.text),
                    ),
                  ),
                ],
              ),
            ),
          _Section(
            title: 'Connection',
            rows: [
              _Row('Address', widget.client.baseUrl),
              _Row('Network', _network),
              _Row('Live events (SSE)', switch (sse) {
                EventsState.live => 'connected',
                EventsState.connecting => 'connecting…',
                EventsState.reconnecting => 'reconnecting…',
                EventsState.revoked => 'stopped by the PC',
                EventsState.unsupported => 'not supported by this gateway',
                EventsState.idle => 'not started',
              }),
              _Row('Latency', _latencyMs == null ? '—' : '$_latencyMs ms'),
              _Row(
                'Checked',
                _checkedAt == null
                    ? '—'
                    : '${_checkedAt!.hour.toString().padLeft(2, '0')}:${_checkedAt!.minute.toString().padLeft(2, '0')}:${_checkedAt!.second.toString().padLeft(2, '0')}',
              ),
            ],
          ),
          _Section(
            title: 'PC',
            rows: [
              _Row('Hostname', h?.hostname ?? info?.hostname ?? 'unknown'),
              _Row('Gateway version', h?.version ?? info?.version ?? 'unknown'),
              _Row('Host ID', info?.hostId ?? 'unknown'),
              _Row('Password set', (info?.passwordSet ?? false) ? 'yes' : 'no'),
            ],
          ),
          _Section(
            title: 'Harness',
            rows: [
              _Row('Adapter', '${widget.client.harnessName} (${widget.client.harnessId})'),
              _Row('Capabilities', h == null ? 'unknown' : (h.capabilities.isEmpty ? '—' : h.capabilities.join(', '))),
              if (widget.client.harnessHint.isNotEmpty) _Row('Hint', widget.client.harnessHint),
            ],
          ),
          _Section(
            title: 'This device',
            rows: [
              _Row('Scopes', widget.client.scopes.isEmpty ? '—' : widget.client.scopes.join(', ')),
              _Row('Master token', widget.client.isMaster ? 'yes' : 'no'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'If the phone switches between Wi-Fi and mobile data, the app reconnects by itself and keeps using the address of this PC it was remembered on.',
            style: TextStyle(fontSize: 12, height: 1.45, color: BColor.muted),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, title).toUpperCase(),
            style: TextStyle(fontSize: 11, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: BColor.muted),
          ),
          const SizedBox(height: 4),
          ...rows,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: BColor.dim)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.text),
            ),
          ),
        ],
      ),
    );
  }
}
