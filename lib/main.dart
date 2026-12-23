import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_lock.dart';
import 'app_settings.dart';
import 'device_identity.dart';
import 'l10n.dart';
import 'platform_native.dart';
import 'saved_hosts.dart';
import 'screens/connect_screen.dart';
import 'screens/home_screen.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'update_center.dart';
import 'widgets/brand_logo.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await L10n.load(prefs);
  await ThemeController.instance.load(prefs);
  unawaited(NativePlatform.init());
  // Automatic update check on every app start (Settings → Updates can turn
  // it off). It runs in the background, never blocks the UI, and feeds the
  // "Update available" indicator in the menus and the banner on Home.
  if (AppSettings.updateCheckOnStartup(prefs)) {
    unawaited(UpdateCenter.instance.checkAtStartup(prefs));
  }
  runApp(PocketHarnessApp(prefs: prefs));
}

class PocketHarnessApp extends StatelessWidget {
  const PocketHarnessApp({super.key, required this.prefs});

  final SharedPreferences prefs;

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
          return AppLockGate(prefs: prefs, child: out);
        },
        home: _StartGate(prefs: prefs),
      ),
    );
  }
}

class _StartGate extends StatefulWidget {
  const _StartGate({required this.prefs});

  final SharedPreferences prefs;

  @override
  State<_StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<_StartGate> {
  Widget? _page;

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Future<void> _probe() async {
    final saved = ConnectionStore.load(widget.prefs);
    if (saved == null) {
      if (!mounted) return;
      setState(() => _page = ConnectScreen(prefs: widget.prefs));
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
      setState(() => _page = HomeScreen(client: client, prefs: widget.prefs, hostname: health.hostname));
    } catch (e) {
      if (!mounted) return;
      setState(() => _page = ConnectScreen(
            prefs: widget.prefs,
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
