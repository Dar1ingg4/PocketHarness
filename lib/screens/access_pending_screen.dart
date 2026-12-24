import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_role.dart';
import '../app_settings.dart';
import '../device_identity.dart';
import '../models.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'host_screen.dart';

/// Shown after the phone has asked the PC for access: polls the bridge until
/// the PC user approves (picking permissions + "Remember this device") or
/// denies the request in the admin page.
class AccessPendingScreen extends StatefulWidget {
  const AccessPendingScreen({
    super.key,
    required this.prefs,
    required this.baseUrl,
    required this.request,
    required this.deviceName,
    this.role = AppRole.user,
  });

  final SharedPreferences prefs;
  final String baseUrl;
  final AccessRequestInfo request;
  final String deviceName;

  /// Host requests ask the PC user to tick "Host mode" when approving.
  final AppRole role;

  @override
  State<AccessPendingScreen> createState() => _AccessPendingScreenState();
}

class _AccessPendingScreenState extends State<AccessPendingScreen> {
  Timer? _timer;
  bool _polling = false;
  bool _finishing = false;
  String? _netError;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    final ms = widget.request.expiresAt - DateTime.now().millisecondsSinceEpoch;
    _secondsLeft = ms > 0 ? (ms / 1000).ceil() : 0;
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _finishing) return;
      setState(() => _secondsLeft = _secondsLeft > 2 ? _secondsLeft - 2 : 0);
      _poll();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_polling || _finishing) return;
    _polling = true;
    try {
      final res = await ApiClient.pollAccess(
        baseUrl: widget.baseUrl,
        requestId: widget.request.requestId,
        pollToken: widget.request.pollToken,
      );
      if (!mounted || _finishing) return;
      if (_netError != null) setState(() => _netError = null);
      switch (res.status) {
        case 'pending':
          break;
        case 'approved':
          await _finish(res);
          break;
        case 'denied':
          _popWithMessage('Access denied on the PC.');
          break;
        case 'expired':
          _popWithMessage('The request expired after 5 minutes. Try again.');
          break;
        default:
          _popWithMessage('The request is no longer valid (the bridge may have restarted). Try again.');
      }
    } catch (e) {
      if (mounted && !_finishing) setState(() => _netError = e.toString());
    } finally {
      _polling = false;
    }
  }

  void _popWithMessage(String message) {
    if (!mounted || _finishing) return;
    _finishing = true;
    _timer?.cancel();
    Navigator.of(context).pop(message);
  }

  Future<void> _finish(AccessPollResult res) async {
    _finishing = true;
    _timer?.cancel();
    final token = res.token ?? '';
    final client = ApiClient(baseUrl: widget.baseUrl, token: token, scopes: res.scopes, isMaster: false);
    String? hostname;
    final info = await ApiClient.authInfo(baseUrl: widget.baseUrl);
    try {
      hostname = (await client.health()).hostname;
    } catch (_) {}
    await ConnectionStore.save(
      widget.prefs,
      SavedConnection(
        baseUrl: client.baseUrl,
        token: token,
        hostname: hostname,
        scopes: res.scopes,
        deviceName: widget.deviceName,
        isMaster: false,
      ),
    );
    // Remember the device key for this host: next time the PC lets this phone
    // in without a password (until the access is revoked).
    await DeviceIdentityStore.save(widget.prefs, client.baseUrl, deviceId: res.deviceId, token: token, hostId: info?.hostId);
    await StopHoldStore.clear(widget.prefs, client.baseUrl);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => widget.role == AppRole.host
            ? HostScreen(client: client, prefs: widget.prefs, hostname: hostname)
            : HomeScreen(client: client, prefs: widget.prefs, hostname: hostname),
      ),
      (route) => false,
    );
  }

  String get _countdown {
    final s = _secondsLeft;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final host = Uri.tryParse(widget.baseUrl)?.host ?? widget.baseUrl;
    return Scaffold(
      appBar: AppBar(title: const Text('Request access')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: BColor.amber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: BColor.amber.withValues(alpha: 0.5)),
                      ),
                      child: Icon(Icons.hourglass_top_rounded, size: 30, color: BColor.amber),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Waiting for approval on the PC',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: BColor.text),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Device: ${widget.deviceName} · bridge: $host',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: BColor.dim),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BColor.panel,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BColor.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Approve this request on the PC',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: BColor.text),
                        ),
                        SizedBox(height: 8),
                        Text(
                          '1. Open http://127.0.0.1:8787/admin in a browser on the PC running the PocketHarness gateway.\n'
                          '2. In “Access requests” choose permissions for this device: View, Control, Model (and Admin if needed).\n'
                          '3. Tick “Remember this device” (stays approved until revoked) and press Approve.',
                          style: TextStyle(fontSize: 12.5, height: 1.5, color: BColor.dim),
                        ),
                        if (widget.role == AppRole.host) ...[
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(Icons.screen_share_rounded, size: 16, color: BColor.accent),
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'This phone asked to act as a host: tick “Host mode” in the request.',
                                  style: TextStyle(fontSize: 12.5, height: 1.45, color: BColor.text),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 10),
                      Text(
                        'Waiting… request expires in $_countdown',
                        style: TextStyle(fontSize: 13, color: BColor.dim),
                      ),
                    ],
                  ),
                  if (_netError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Connection lost, retrying: $_netError',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: BColor.amber),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Request ID: ${widget.request.requestId}',
                      style: TextStyle(fontSize: 11, color: BColor.muted, fontFamily: 'monospace'),
                    ),
                  ),
                  const SizedBox(height: 22),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
