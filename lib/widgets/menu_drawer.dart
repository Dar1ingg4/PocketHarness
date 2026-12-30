import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../app_settings.dart';
import '../device_identity.dart';
import '../host_hub.dart';
import '../saved_hosts.dart';
import '../screens/connect_screen.dart';
import '../theme.dart';
import '../update_center.dart';
import 'brand_logo.dart';
import 'thank_you_sheet.dart';

/// Opens the connect screen to sign in to another PC (or add a new one).
///
/// With multi-host a connection managed by [HostHub] stays alive in the
/// background (its notifications and queued work keep flowing), so the connect
/// screen is pushed on top and Back returns to the current PC. A standalone
/// client (tests, legacy callers) is closed and replaced for good, so its SSE
/// stream and polling stop and the PC stops showing this device as active.
void openConnectScreen(BuildContext context, SharedPreferences prefs, ApiClient client, {String? url}) {
  final saved = ConnectionStore.load(prefs);
  final target = url ?? saved?.baseUrl ?? client.baseUrl;
  // Do not let a snackbar from the screen we are leaving land on the connect
  // screen (e.g. a request that failed because the client is being closed).
  ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
  final hubManaged = HostHub.instance.hostForClient(client) != null;
  if (hubManaged) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ConnectScreen(
          prefs: prefs,
          initialUrl: target,
        ),
      ),
    );
    return;
  }
  client.close();
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => ConnectScreen(
        prefs: prefs,
        initialUrl: target,
      ),
    ),
    (_) => false,
  );
}

/// "Disconnect" in the menu: asks whether to just disconnect (the PC keeps
/// remembering this device, so it can reconnect without a password) or to also
/// revoke this device's access on the PC, then clears the connection and
/// returns to the connect screen.
Future<void> handleDisconnect(
  BuildContext context, {
  required ApiClient client,
  required SharedPreferences prefs,
}) async {
  final host = Uri.tryParse(client.baseUrl)?.host ?? client.baseUrl;
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: BColor.panel,
      title: const Text('Disconnect', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      content: Text(
        'Disconnect from $host?\n\n'
        'This device is remembered on the PC, so you can reconnect without a password. '
        '“Revoke access” also removes this device on the PC: next time you will need the remote-control password and approval.',
        style: const TextStyle(fontSize: 14, height: 1.4),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop('cancel'), child: const Text('Cancel')),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: BColor.red),
          onPressed: () => Navigator.of(ctx).pop('revoke'),
          child: const Text('Revoke access'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 42)),
          onPressed: () => Navigator.of(ctx).pop('disconnect'),
          child: const Text('Disconnect'),
        ),
      ],
    ),
  );
  if (choice == null || choice == 'cancel') return;
  if (!context.mounted) return;
  if (choice == 'revoke') {
    try {
      await client.revokeSelf();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not revoke access on the PC: $e')),
        );
      }
      return;
    }
    await DeviceIdentityStore.remove(prefs, client.baseUrl);
  } else {
    // Plain disconnect: tell the PC right away so the "Remote control active"
    // overlay disappears promptly. Best-effort — older gateways answer 404,
    // and the local disconnect must still go through.
    try {
      await client.disconnectSelf();
    } catch (_) {}
  }
  // Stop SSE + polling before the screen changes, so nothing on this device
  // can keep the PC thinking it is still in use. A host managed by the hub
  // also loses its notification center and background connection.
  final baseUrl = client.baseUrl;
  final hubManaged = HostHub.instance.hostForClient(client) != null;
  HostHub.instance.remove(baseUrl);
  if (!hubManaged) client.close();
  await StopHoldStore.clear(prefs, baseUrl);
  await ConnectionStore.clear(prefs);
  if (!context.mounted) return;
  if (hubManaged) {
    // The hub is empty now (or still holds other PCs): show the connect
    // screen on a fresh stack, exactly like a plain disconnect.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => ConnectScreen(prefs: prefs)),
      (_) => false,
    );
    return;
  }
  openConnectScreen(context, prefs, client);
}

String _deviceSummary(ApiClient client, SharedPreferences prefs) {
  return prefs.getString('device_name') ?? 'Paired device';
}

String _accessSummary(ApiClient client) {
  final s = client.scopes;
  final parts = <String>[
    if (s.contains('view')) 'View',
    if (s.contains('send')) 'Control',
    if (s.contains('models')) 'Model',
    if (s.contains('admin')) 'Admin',
    if (s.contains('userFiles')) 'User files',
    if (s.contains('hostFiles')) 'Host files',
    if (s.contains('host')) 'Host mode',
  ];
  return parts.isEmpty ? 'No permissions' : parts.join(' · ');
}

/// Bottom sheet with the current connection details, Reconnect and
/// Change connection. Used by both the Home and the Session screen.
Future<void> showConnectionSheet(
  BuildContext context, {
  required ApiClient client,
  required SharedPreferences prefs,
  required String? hostname,
  required Future<void> Function() onReconnect,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: BColor.panel,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Connection', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            _InfoRow(label: 'Bridge', value: client.baseUrl),
            _InfoRow(label: 'PC', value: hostname ?? '—'),
            _InfoRow(label: 'Device', value: _deviceSummary(client, prefs)),
            _InfoRow(label: 'Access', value: _accessSummary(client)),
            const SizedBox(height: 16),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                backgroundColor: BColor.panelHi,
                foregroundColor: BColor.text,
                minimumSize: const Size.fromHeight(46),
              ),
              onPressed: () {
                Navigator.of(sheetCtx).pop();
                onReconnect();
              },
              child: const Text('Reconnect'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                Navigator.of(sheetCtx).pop();
                openConnectScreen(context, prefs, client);
              },
              child: const Text('Change connection'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Left navigation drawer shared by the Home and Session screens: connection
/// info, host switching, quick connect and disconnect.
class AppMenuDrawer extends StatelessWidget {
  const AppMenuDrawer({
    super.key,
    required this.client,
    required this.prefs,
    required this.hostname,
    required this.onClose,
    required this.onConnectionInfo,
    required this.onGoToConnect,
    required this.onDisconnect,
    this.onShowSettings,
    this.onCheckUpdates,
    this.onShowLimits,
    this.onShowDiagnostics,
    this.appVersion,
  });

  final ApiClient client;
  final SharedPreferences prefs;
  final String? hostname;
  final VoidCallback onClose;
  final VoidCallback onConnectionInfo;
  final void Function({String? url}) onGoToConnect;
  final VoidCallback onDisconnect;

  /// Opens the app settings sheet (null hides the entry).
  final VoidCallback? onShowSettings;

  /// Opens the in-app update check (null hides the entry).
  final VoidCallback? onCheckUpdates;

  /// Opens the Billing-style sheet with the plan and weekly usage limits.
  final VoidCallback? onShowLimits;

  /// Opens the connection diagnostics screen (null hides the entry).
  final VoidCallback? onShowDiagnostics;
  final String? appVersion;

  @override
  Widget build(BuildContext context) {
    final hosts = HostStore.load(prefs);
    final harness = client.harnessName.isNotEmpty
        ? client.harnessName
        : (client.harnessId.isNotEmpty ? client.harnessId : 'harness');
    return Drawer(
      backgroundColor: BColor.panel,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandWideLogo(height: 62, alignment: Alignment.centerLeft),
                  const SizedBox(height: 6),
                  Text(
                    '${hostname ?? 'PC'} · $harness',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: BColor.dim),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: BColor.border),
            ListTile(
              dense: true,
              leading: Icon(Icons.settings_outlined, size: 20, color: BColor.dim),
              title: Text('Connection & access', style: TextStyle(fontSize: 14, color: BColor.text)),
              subtitle: Text(
                '${_deviceSummary(client, prefs)} · ${_accessSummary(client)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: BColor.dim),
              ),
              onTap: () {
                onClose();
                onConnectionInfo();
              },
            ),
            ListTile(
              dense: true,
              leading: Icon(Icons.dns_outlined, size: 20, color: BColor.dim),
              title: Text('Change host / add host', style: TextStyle(fontSize: 14, color: BColor.text)),
              subtitle: Text(
                prettyBridgeAddress(client.baseUrl),
                style: TextStyle(fontSize: 11.5, color: BColor.dim, fontFamily: 'monospace'),
              ),
              onTap: () {
                onClose();
                onGoToConnect();
              },
            ),
            if (onShowDiagnostics != null)
              ListTile(
                key: const ValueKey('menu-diagnostics'),
                dense: true,
                leading: Icon(Icons.monitor_heart_outlined, size: 20, color: BColor.dim),
                title: Text('Connection diagnostics', style: TextStyle(fontSize: 14, color: BColor.text)),
                subtitle: Text(
                  'Latency, SSE, harness capabilities',
                  style: TextStyle(fontSize: 11.5, color: BColor.dim),
                ),
                onTap: () {
                  onClose();
                  onShowDiagnostics!();
                },
              ),
            if (onShowSettings != null)
              ListTile(
                key: const ValueKey('menu-settings'),
                dense: true,
                leading: Icon(Icons.tune_rounded, size: 20, color: BColor.dim),
                title: Text('Settings', style: TextStyle(fontSize: 14, color: BColor.text)),
                onTap: () {
                  onClose();
                  onShowSettings!();
                },
              ),
            Divider(height: 1, color: BColor.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'QUICK CONNECT',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BColor.muted, letterSpacing: 0.6),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      onClose();
                      onGoToConnect();
                    },
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add host'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: HostHub.instance,
                builder: (context, _) {
                  final hub = HostHub.instance;
                  if (hosts.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Text(
                        'Saved hosts appear here for one-tap switching. Open the connect screen to add one.',
                        style: TextStyle(fontSize: 12.5, height: 1.45, color: BColor.dim),
                      ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    children: [
                      for (final h in hosts)
                        Builder(builder: (context) {
                          final connected = hub.hostFor(h.baseUrl, hostId: h.hostId);
                          final isCurrent = connected != null && identical(connected, hub.active);
                          final isThisHost = hub.isActive(client.baseUrl);
                          final active = isCurrent || (isThisHost && h.baseUrl == client.baseUrl);
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              connected != null
                                  ? (active ? Icons.check_circle_rounded : Icons.cloud_done_rounded)
                                  : Icons.dns_outlined,
                              size: 20,
                              color: active
                                  ? BColor.green
                                  : (connected != null ? BColor.accent : BColor.dim),
                            ),
                            title: Text(h.label, style: TextStyle(fontSize: 14, color: BColor.text)),
                            subtitle: Text(
                              connected != null && !active
                                  ? '${h.address} · ${tr(context, 'Connected')}'
                                  : h.address,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: connected != null && !active ? BColor.accent : BColor.dim,
                                fontFamily: 'monospace',
                              ),
                            ),
                            onTap: () {
                              onClose();
                              if (active) return;
                              if (connected != null) {
                                // Already connected in the background: switch
                                // to this PC without signing in again.
                                hub.activate(connected.baseUrl);
                                return;
                              }
                              onGoToConnect(url: h.address);
                            },
                          );
                        }),
                    ],
                  );
                },
              ),
            ),
            Divider(height: 1, color: BColor.border),
            if (onShowLimits != null)
              ListTile(
                key: const ValueKey('menu-limits'),
                dense: true,
                leading: Icon(Icons.data_usage_rounded, size: 20, color: BColor.dim),
                title: Text('Usage limits', style: TextStyle(fontSize: 14, color: BColor.text)),
                subtitle: Text(
                  'Plan and weekly limits',
                  style: TextStyle(fontSize: 11.5, color: BColor.dim),
                ),
                onTap: () {
                  onClose();
                  onShowLimits!();
                },
              ),
            if (onCheckUpdates != null)
              ListenableBuilder(
                listenable: UpdateCenter.instance,
                builder: (context, _) {
                  final up = UpdateCenter.instance;
                  final update = up.available;
                  final hasUpdate = update != null;
                  final ver = up.currentVersion.isNotEmpty ? up.currentVersion : (appVersion ?? '');
                  final subtitle = hasUpdate
                      ? 'PocketHarness ${update.version} is available${ver.isNotEmpty ? ' · you have $ver' : ''}'
                      : (ver.isNotEmpty ? 'PocketHarness $ver' : 'PocketHarness');
                  return ListTile(
                    key: const ValueKey('menu-check-updates'),
                    dense: true,
                    leading: Icon(
                      hasUpdate ? Icons.system_update_rounded : Icons.system_update_outlined,
                      size: 20,
                      color: hasUpdate ? BColor.accent : BColor.dim,
                    ),
                    title: Text(
                      hasUpdate ? 'Update available' : 'Check for updates',
                      style: TextStyle(
                        fontSize: 14,
                        color: hasUpdate ? BColor.accent : BColor.text,
                        fontWeight: hasUpdate ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    subtitle: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: hasUpdate ? BColor.accent : BColor.dim,
                      ),
                    ),
                    trailing: hasUpdate
                        ? Container(
                            key: const ValueKey('menu-update-dot'),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(color: BColor.accent, shape: BoxShape.circle),
                          )
                        : null,
                    onTap: () {
                      onClose();
                      onCheckUpdates!();
                    },
                  );
                },
              ),
            ListTile(
              dense: true,
              key: const ValueKey('menu-thank-you'),
              leading: Icon(Icons.favorite_outline_rounded, size: 20, color: BColor.accent),
              title: Text('Thank the author', style: TextStyle(fontSize: 14, color: BColor.text)),
              onTap: () {
                onClose();
                showThankYouSheet(context);
              },
            ),
            ListTile(
              leading: Icon(Icons.logout_rounded, size: 20, color: BColor.red),
              title: Text('Disconnect', style: TextStyle(fontSize: 14, color: BColor.red)),
              onTap: () {
                onClose();
                onDisconnect();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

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
            width: 64,
            child: Text(label, style: TextStyle(fontSize: 13, color: BColor.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 13, color: BColor.text),
            ),
          ),
        ],
      ),
    );
  }
}
