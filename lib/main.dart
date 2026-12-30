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
import 'host_hub.dart';
import 'l10n.dart';
import 'platform_native.dart';
import 'screens/connect_screen.dart';
import 'screens/role_screen.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'tls_pins.dart';
import 'update_center.dart';
import 'widgets/brand_logo.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await L10n.load(prefs);
  AppRoleController.load(prefs);
  await ThemeController.instance.load(prefs);
  // Pinned certificates of HTTPS gateways (TOFU, see TlsTrust).
  await TlsTrust.instance.load(prefs);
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
        // The hub shows a host's chat list when a notification of a
        // background PC is tapped or a connected host is picked in the menu.
        navigatorKey: HostHub.instance.navigatorKey,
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
/// launch, then ConnectScreen). The app never connects on its own at startup —
/// neither to the PC (user role) nor as a phone host (host role): the connect
/// screen opens with the last host filled in and waits for Connect.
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
    _route();
  }

  void _route() {
    final role = AppRoleController.load(widget.prefs);
    if (role == null) {
      _page = RoleScreen(prefs: widget.prefs);
      return;
    }
    final saved = ConnectionStore.load(widget.prefs);
    if (saved == null) {
      _page = ConnectScreen(prefs: widget.prefs, role: role);
      return;
    }
    // No automatic connection on app start — for the PC user role and for
    // the phone host role alike. The last host is filled in; the sign-in
    // (silent for a remembered device) starts only when the user taps Connect.
    final held = StopHoldStore.isHeld(widget.prefs, saved.baseUrl);
    _page = ConnectScreen(
      prefs: widget.prefs,
      role: role,
      initialUrl: saved.baseUrl,
      initialNotice: held ? 'Remote control was stopped on the PC. Tap Connect to sign in again.' : null,
    );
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
