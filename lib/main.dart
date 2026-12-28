import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_lock.dart';
import 'app_role.dart';
import 'app_settings.dart';
import 'desktop/ui/desktop_app.dart';
import 'device_identity.dart';
import 'l10n.dart';
import 'platform_native.dart';
import 'saved_hosts.dart';
import 'screens/connect_screen.dart';
import 'screens/home_screen.dart';
import 'screens/host_screen.dart';
import 'screens/role_screen.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'update_center.dart';
import 'widgets/brand_logo.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await L10n.load(prefs);
  AppRoleController.load(prefs);
  await ThemeController.instance.load(prefs);
  ThemeController.instance.setSystemBrightness(
    WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light,
  );
  // Desktop builds run the PC control room instead of the phone UI: gateway
  // start/stop, connections, pairing, access, harness debug launches, logs.
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    runApp(PocketHarnessDesktopApp(prefs: prefs));
    return;
  }
  unawaited(NativePlatform.init());
  // Automatic update checks (Settings → Updates can turn them off): once on
  // every app start and then every 4 hours while the app is running. They run
  // in the background, never block the UI, and feed the "Update available"
  // indicator in the menus and the banner on Home.
  UpdateCenter.instance.startPeriodic(prefs);
  if (AppSettings.updateCheckOnStartup(prefs)) {
    unawaited(UpdateCenter.instance.checkAtStartup(prefs));
  }
  runApp(PocketHarnessApp(prefs: prefs));
}

class PocketHarnessApp extends StatefulWidget {
  const PocketHarnessApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<PocketHarnessApp> createState() => _PocketHarnessAppState();
}

class _PocketHarnessAppState extends State<PocketHarnessApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The "System" theme follows the phone's light/dark switch live.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ThemeController.instance.setSystemBrightness(
        WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light,
      );
    });
  }

  @override
  void didChangePlatformBrightness() {
    ThemeController.instance.setSystemBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeController.instance;
    return ListenableBuilder(
      listenable: theme,
      builder: (context, _) => MaterialApp(
        title: 'PocketHarness',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        builder: (context, child) {
          Widget out = L10nScope(
            notifier: L10n.language,
            child: child ?? const SizedBox.shrink(),
          );
          if ((theme.fontScale - 1.0).abs() > 0.001) {
            final mq = MediaQuery.of(context);
            out = MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(14) / 14 * theme.fontScale)),
              child: out,
            );
          }
          // Status bar icons flip with the palette so they stay visible in the
          // light theme (screens with an AppBar still set their own style).
          out = AnnotatedRegion<SystemUiOverlayStyle>(
            value: BColor.isLight ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
            child: out,
          );
          return AppLockGate(prefs: widget.prefs, child: out);
        },
        home: StartGate(prefs: widget.prefs),
      ),
    );
  }
}

/// Root gate: picks the next screen for the saved role (RoleScreen on first
/// launch, then Home for the user role or HostScreen for the host role).
class StartGate extends StatefulWidget {
  const StartGate({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<StartGate> createState() => StartGateState();
}

class StartGateState extends State<StartGate> {
  Widget? _page;

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Widget _forRole(AppRole role, ApiClient client, String? hostname) => role == AppRole.host
      ? HostScreen(client: client, prefs: widget.prefs, hostname: hostname)
      : HomeScreen(client: client, prefs: widget.prefs, hostname: hostname);

  Future<void> _probe() async {
    final role = AppRoleController.load(widget.prefs);
    if (role == null) {
      if (!mounted) return;
      setState(() => _page = RoleScreen(prefs: widget.prefs));
      return;
    }
    final saved = ConnectionStore.load(widget.prefs);
    if (saved == null) {
      if (!mounted) return;
      setState(() => _page = ConnectScreen(prefs: widget.prefs, role: role));
      return;
    }
    // The PC stopped remote control (■ Stop) and automatic reconnecting is
    // off: wait for the user to tap Connect instead of signing in silently.
    final held = StopHoldStore.isHeld(widget.prefs, saved.baseUrl);
    const heldNotice = 'Remote control was stopped on the PC. Tap Connect to sign in again.';
    if (held && !AppSettings.autoReconnectAfterStop(widget.prefs)) {
      if (!mounted) return;
      setState(() => _page = ConnectScreen(
            prefs: widget.prefs,
            role: role,
            initialUrl: saved.baseUrl,
            initialNotice: heldNotice,
          ));
      return;
    }
    final clientId = await DeviceIdentityStore.clientId(widget.prefs);
    // Silent sign-in: a device the PC remembers gets in without a password.
    // The credential is looked up by the PC's stable hostId too, so a phone
    // remembered via Tailscale signs in through Wi-Fi as well (and vice versa).
    try {
      final resolved = await DeviceIdentityStore.resolveWithInfo(widget.prefs, saved.baseUrl);
      final info = resolved.info;
      final cred = resolved.credential;
      final res = await ApiClient.login(baseUrl: saved.baseUrl, clientId: clientId, token: cred?.token ?? saved.token);
      if (res.status != 'approved' || res.token == null) {
        if (!mounted) return;
        setState(() => _page = ConnectScreen(
              prefs: widget.prefs,
              role: role,
              initialUrl: saved.baseUrl,
              initialNeedPassword: !held,
              initialNotice: held ? heldNotice : null,
            ));
        return;
      }
      final token = res.token!;
      final client = ApiClient(baseUrl: saved.baseUrl, token: token, scopes: res.scopes, isMaster: false);
      final health = await client.health();
      try {
        client.applyAccess(await client.authMe());
      } catch (_) {}
      await ConnectionStore.save(
        widget.prefs,
        SavedConnection(
          baseUrl: client.baseUrl,
          token: token,
          hostname: health.hostname,
          scopes: res.scopes,
          deviceName: saved.deviceName,
          isMaster: false,
        ),
      );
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
      setState(() => _page = _forRole(role, client, health.hostname));
    } catch (e) {
      if (!mounted) return;
      setState(() => _page = ConnectScreen(
            prefs: widget.prefs,
            role: role,
            initialUrl: saved.baseUrl,
            initialError: e.toString(),
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _page ?? const _SplashScreen();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandLogo(size: 96, radius: 24),
            const SizedBox(height: 18),
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
