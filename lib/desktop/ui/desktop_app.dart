import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n.dart';
import '../../theme_controller.dart';
import '../desktop_updater.dart';
import '../gateway_controller.dart';
import 'desktop_shell.dart';
import 'desktop_theme.dart';

/// Root widget of the desktop (Windows / Linux / macOS) build: the PC control
/// room for the PocketHarness gateway on this machine.
class PocketHarnessDesktopApp extends StatefulWidget {
  const PocketHarnessDesktopApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<PocketHarnessDesktopApp> createState() => _PocketHarnessDesktopAppState();
}

class _PocketHarnessDesktopAppState extends State<PocketHarnessDesktopApp> with WidgetsBindingObserver {
  late final GatewayController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeController.instance.setSystemBrightness(
      WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light,
    );
    _controller = GatewayController(widget.prefs);
    _controller.init();
    // Desktop builds check GitHub Releases on every launch (silent, never
    // blocks the UI): a newer version shows up in Overview and Settings.
    unawaited(DesktopUpdater.instance.check());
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
    _controller.dispose();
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
        theme: buildDesktopTheme(),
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
          return out;
        },
        home: DesktopShell(controller: _controller, prefs: widget.prefs),
      ),
    );
  }
}
