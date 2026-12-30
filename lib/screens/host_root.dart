import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../host_hub.dart';
import 'connect_screen.dart';
import 'home_screen.dart';

/// Root of the signed-in part of the app. With multi-host the hub decides
/// which PC is on screen: the active host's Home, or the connect screen when
/// no PC is connected.
class HostRoot extends StatelessWidget {
  const HostRoot({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HostHub.instance,
      builder: (context, _) {
        final active = HostHub.instance.active;
        if (active == null) return ConnectScreen(prefs: prefs);
        return HomeScreen(
          key: ValueKey<HubHost>(active),
          client: active.client,
          prefs: active.prefs,
          hostname: active.hostname.isEmpty ? null : active.hostname,
        );
      },
    );
  }
}
