import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_role.dart';
import '../host/host_native.dart';
import '../host/host_service.dart';
import '../theme.dart';
import '../widgets/l10n_text.dart';
import 'role_screen.dart';

/// Host mode: this phone is used from the PC by the AI agent. The screen shows
/// the connection state, explains and toggles the Android permissions
/// (screen capture, accessibility, shell) and lists the commands the PC sent.
class HostScreen extends StatefulWidget {
  const HostScreen({
    super.key,
    required this.client,
    required this.prefs,
    this.hostname,
    this.service,
    this.native,
    this.showOnboarding = true,
  });

  final ApiClient client;
  final SharedPreferences prefs;
  final String? hostname;

  /// Injected in tests; when null the screen creates and owns its service.
  final HostService? service;
  final HostNativeApi? native;

  /// Tests can skip the first-run permissions dialog.
  final bool showOnboarding;

  @override
  State<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<HostScreen> with WidgetsBindingObserver {
  late final HostService _service;
  late final bool _ownsService;
  bool _screenBusy = false;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.service == null;
    _service = widget.service ??
        HostService(client: widget.client, prefs: widget.prefs, native: widget.native);
    _service.addListener(_onService);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_service.refreshPermissions(announce: false));
    unawaited(_service.start());
    if (widget.showOnboarding) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowOnboarding());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _service.removeListener(_onService);
    if (_ownsService) _service.dispose();
    super.dispose();
  }

  void _onService() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the accessibility settings or the consent dialog:
    // refresh what the phone allows now and tell the PC.
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_service.refreshPermissions());
    }
  }

  Future<void> _maybeShowOnboarding() async {
    if (!mounted) return;
    if (AppRoleController.hostOnboardingSeen(widget.prefs)) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _HostOnboardingDialog(),
    );
    await AppRoleController.markHostOnboardingSeen(widget.prefs);
  }

  Future<void> _allowScreen() async {
    if (_screenBusy) return;
    setState(() => _screenBusy = true);
    final ok = await _service.requestScreen();
    if (!mounted) return;
    setState(() => _screenBusy = false);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Screen capture was not allowed.')),
      );
    }
  }

  Future<void> _stopScreen() async {
    if (_screenBusy) return;
    setState(() => _screenBusy = true);
    await _service.stopScreen();
    if (mounted) setState(() => _screenBusy = false);
  }

  Future<void> _openAccessibility() async {
    final ok = await _service.openAccessibilitySettings();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Android settings.')),
      );
      return;
    }
    // When the activity pauses and resumes the lifecycle callback refreshes
    // the status; also refresh shortly in case the settings screen is skipped.
    unawaited(Future<void>.delayed(const Duration(seconds: 1), () {
      if (mounted) unawaited(_service.refreshPermissions());
    }));
  }

  Future<void> _changeRole() async {
    await _service.stop();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RoleScreen(prefs: widget.prefs)),
    );
    // Back from the role screen without switching: offer to start again.
    if (mounted) unawaited(_service.refreshPermissions());
  }

  @override
  Widget build(BuildContext context) {
    final st = _service.state;
    final perms = _service.permissions;
    final deviceName = widget.prefs.getString('device_name') ?? 'Android phone';
    return Scaffold(
      key: const Key('host-screen'),
      backgroundColor: BColor.bg,
      appBar: AppBar(
        backgroundColor: BColor.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Phone host', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            key: const Key('host-change-role'),
            tooltip: tr(context, 'Change role'),
            icon: Icon(Icons.swap_horiz_rounded, color: BColor.dim),
            onPressed: _changeRole,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStatusCard(context, st),
                  const SizedBox(height: 12),
                  _buildDeviceCard(context, deviceName, perms),
                  const SizedBox(height: 12),
                  _buildPermissionsCard(context, perms),
                  const SizedBox(height: 12),
                  _buildCommandsCard(context),
                  const SizedBox(height: 16),
                  if (_service.isActive)
                    OutlinedButton.icon(
                      key: const Key('host-stop'),
                      onPressed: () => _service.stop(),
                      icon: Icon(Icons.stop_circle_outlined, size: 19, color: BColor.red),
                      label: Text('Stop hosting', style: TextStyle(color: BColor.red, fontWeight: FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: BColor.red.withValues(alpha: 0.6)),
                      ),
                    )
                  else
                    FilledButton.icon(
                      key: const Key('host-start'),
                      onPressed: _service.start,
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: const Text('Start hosting'),
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _changeRole,
                    child: const Text('Change role'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- status ---------------------------------------------------------------

  Widget _buildStatusCard(BuildContext context, HostConnState st) {
    late final IconData icon;
    late final Color color;
    late final String title;
    String? subtitle;
    Widget? action;
    var spinning = false;
    switch (st) {
      case HostConnState.connected:
        icon = Icons.cell_tower_rounded;
        color = BColor.green;
        title = 'Hosting is active';
        subtitle = 'The PC agent can control this phone while this screen is open.';
        break;
      case HostConnState.connecting:
        icon = Icons.sync_rounded;
        color = BColor.amber;
        title = 'Connecting to the PC…';
        spinning = true;
        break;
      case HostConnState.reconnecting:
        icon = Icons.sync_problem_rounded;
        color = BColor.amber;
        title = 'Reconnecting…';
        subtitle = _service.message;
        spinning = true;
        break;
      case HostConnState.stoppedByPc:
        icon = Icons.block_rounded;
        color = BColor.red;
        title = 'Stopped on the PC';
        subtitle = 'The PC stopped remote control for this phone. Tap Reconnect to host again.';
        action = FilledButton.tonal(
          key: const Key('host-reconnect'),
          onPressed: _service.start,
          style: _compactFilled,
          child: const Text('Reconnect'),
        );
        break;
      case HostConnState.forbidden:
        icon = Icons.key_off_rounded;
        color = BColor.amber;
        title = 'Host permission is missing';
        subtitle = 'On the PC open the admin page, find this device and tick “Host mode”, then tap Check again.';
        action = OutlinedButton(
          key: const Key('host-check-again'),
          onPressed: _service.start,
          style: _compactOutlined,
          child: const Text('Check again'),
        );
        break;
      case HostConnState.offline:
        icon = Icons.wifi_off_rounded;
        color = BColor.red;
        title = 'Cannot reach the PC';
        subtitle = _service.message;
        action = OutlinedButton(
          key: const Key('host-try-again'),
          onPressed: _service.start,
          style: _compactOutlined,
          child: const Text('Try again'),
        );
        break;
      case HostConnState.idle:
        icon = Icons.pause_circle_outline_rounded;
        color = BColor.muted;
        title = 'Not hosting';
        subtitle = 'Nothing is shared with the PC right now.';
        break;
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: spinning
                    ? Padding(
                        padding: const EdgeInsets.all(11),
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
                      )
                    : Icon(icon, size: 22, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          key: const Key('host-status-dot'),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: BColor.text)),
                        ),
                      ],
                    ),
                    if (subtitle != null && subtitle.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(subtitle, style: TextStyle(fontSize: 12.8, height: 1.42, color: BColor.dim)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Align(alignment: Alignment.centerLeft, child: action),
            ),
        ],
      ),
    );
  }

  Widget _buildDeviceCard(BuildContext context, String deviceName, HostStatus? perms) {
    final pc = widget.hostname?.isNotEmpty == true ? widget.hostname! : widget.client.baseUrl;
    final model = perms?.model.isNotEmpty == true ? perms!.model : deviceName;
    final android = perms?.android.isNotEmpty == true ? 'Android ${perms!.android}' : '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.smartphone_rounded, size: 17, color: BColor.dim),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  model + (android.isNotEmpty ? ' · $android' : ''),
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: BColor.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.computer_rounded, size: 17, color: BColor.dim),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'PC: $pc',
                  style: TextStyle(fontSize: 12.5, color: BColor.dim, fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---- permissions ------------------------------------------------------------

  Widget _buildPermissionsCard(BuildContext context, HostStatus? perms) {
    final screen = perms?.screen ?? false;
    final accessibility = perms?.accessibility ?? false;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Permissions on this phone',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: BColor.text),
          ),
          const SizedBox(height: 4),
          _permRow(
            key: const Key('host-perm-screen'),
            icon: Icons.screen_share_rounded,
            title: 'Screen capture',
            subtitle: 'The agent can see the screen',
            on: screen,
            trailing: screen
                ? TextButton(
                    key: const Key('host-stop-screen'),
                    onPressed: _screenBusy ? null : _stopScreen,
                    style: _compactText,
                    child: const Text('Stop'),
                  )
                : FilledButton.tonal(
                    key: const Key('host-allow-screen'),
                    onPressed: _screenBusy ? null : _allowScreen,
                    style: _compactFilled,
                    child: const Text('Allow'),
                  ),
          ),
          Divider(height: 1, color: BColor.border),
          _permRow(
            key: const Key('host-perm-accessibility'),
            icon: Icons.touch_app_rounded,
            title: 'Accessibility',
            subtitle: 'Tap, swipe, type and read the screen',
            on: accessibility,
            trailing: OutlinedButton(
              key: const Key('host-open-accessibility'),
              onPressed: _openAccessibility,
              style: _compactOutlined,
              child: const Text('Open settings'),
            ),
          ),
          if (!accessibility) _buildRestrictedHint(context),
          Divider(height: 1, color: BColor.border),
          _permRow(
            key: const Key('host-perm-shell'),
            icon: Icons.terminal_rounded,
            title: 'Shell commands',
            subtitle: 'Inside the PocketHarness app sandbox (not root)',
            on: true,
            trailing: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  /// Android 13+ blocks the accessibility switch for apps installed from an
  /// APK until the user allows restricted settings in App info.
  Widget _buildRestrictedHint(BuildContext context) {
    return Container(
      key: const Key('host-restricted-hint'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color: BColor.amber.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BColor.amber.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: BColor.amber),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'If Android blocks the Accessibility switch for apps installed from an APK: open App info → ⋮ → Allow restricted settings.',
              style: TextStyle(fontSize: 11.8, height: 1.38, color: BColor.dim),
            ),
          ),
          const SizedBox(width: 4),
          TextButton(
            key: const Key('host-open-app-info'),
            onPressed: _openAppInfo,
            style: _compactText,
            child: const Text('App info'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAppInfo() async {
    final ok = await _service.openAppInfoSettings();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open Android settings.')),
      );
    }
  }

  Widget _permRow({
    Key? key,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool on,
    required Widget trailing,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 21, color: BColor.dim),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: BColor.text)),
                    _StatusChip(on: on),
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 12, height: 1.35, color: BColor.dim)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }

  // The app theme gives buttons `minimumSize: Size.fromHeight(...)`, i.e. an
  // infinite preferred width. Inside a Row (unbounded width) that is invalid
  // ("BoxConstraints forces an infinite width"), so buttons placed next to
  // text need a finite minimum size of their own.
  static final ButtonStyle _compactFilled = FilledButton.styleFrom(
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 14),
  );
  static final ButtonStyle _compactOutlined = OutlinedButton.styleFrom(
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 12),
  );
  static final ButtonStyle _compactText = TextButton.styleFrom(
    minimumSize: const Size(0, 36),
    padding: const EdgeInsets.symmetric(horizontal: 10),
  );

  // ---- recent commands --------------------------------------------------------

  Widget _buildCommandsCard(BuildContext context) {
    final entries = _service.log;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent commands from the PC',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: BColor.text),
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Text(
              'No commands yet. Ask the agent on your PC to use the phone tools.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim),
            )
          else
            for (final e in entries.take(12))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        e.ok ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                        size: 16,
                        color: e.ok ? BColor.green : BColor.red,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.method,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.text, fontFamily: 'monospace'),
                          ),
                          if (!e.ok && e.detail != null && e.detail!.isNotEmpty)
                            Text(e.detail!, style: TextStyle(fontSize: 11.5, height: 1.3, color: BColor.dim)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _hhmmss(e.at),
                      style: TextStyle(fontSize: 11.5, color: BColor.muted, fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  static String _hhmmss(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final color = on ? BColor.green : BColor.amber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        on ? 'On' : 'Off',
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// First-run pop-up: why host mode needs each Android permission.
class _HostOnboardingDialog extends StatelessWidget {
  const _HostOnboardingDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('host-onboarding'),
      backgroundColor: BColor.panel,
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: BColor.accentSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.shield_outlined, size: 21, color: BColor.accent),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Text('Before you start hosting', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PocketHarness needs two Android permissions to let the agent on your PC work with this phone. Here is exactly what each one is for.',
              style: TextStyle(fontSize: 12.8, height: 1.45, color: BColor.dim),
            ),
            const SizedBox(height: 14),
            const _OnboardingItem(
              icon: Icons.screen_share_rounded,
              title: 'Screen',
              body: 'Lets the agent on your PC see what is on this phone\'s screen. Android asks you to confirm every time you start sharing.',
            ),
            const SizedBox(height: 12),
            const _OnboardingItem(
              icon: Icons.touch_app_rounded,
              title: 'Accessibility',
              body: 'Lets it tap, swipe, type and read the screen. Android warns about this permission because it is powerful — PocketHarness uses it only for commands from your paired PC while you are hosting.',
            ),
            const SizedBox(height: 12),
            const _OnboardingItem(
              icon: Icons.terminal_rounded,
              title: 'Shell inside the app',
              body: 'Lets it run commands in PocketHarness\'s own app sandbox (not root).',
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BColor.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(Icons.lock_outline_rounded, size: 15, color: BColor.accent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Nothing is shared until you start hosting. Stop at any time with the Stop hosting button or the notification.',
                      style: TextStyle(fontSize: 12, height: 1.4, color: BColor.text),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('host-onboarding-ok'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Got it'),
        ),
      ],
    );
  }
}

class _OnboardingItem extends StatelessWidget {
  const _OnboardingItem({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: BColor.panelHi,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 18, color: BColor.accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: BColor.text)),
              const SizedBox(height: 2),
              Text(body, style: TextStyle(fontSize: 12.3, height: 1.4, color: BColor.dim)),
            ],
          ),
        ),
      ],
    );
  }
}
