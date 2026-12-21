import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../saved_hosts.dart';
import '../screens/connect_screen.dart';
import '../theme.dart';

/// Opens the connect screen with a fresh navigation stack, so switching the
/// host from a nested chat does not leave stale Home/Session routes behind.
void openConnectScreen(BuildContext context, SharedPreferences prefs, ApiClient client, {String? url}) {
  final saved = ConnectionStore.load(prefs);
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => ConnectScreen(
        prefs: prefs,
        initialUrl: url ?? saved?.baseUrl ?? client.baseUrl,
        initialToken: saved?.isMaster == true ? saved?.token : '',
      ),
    ),
    (_) => false,
  );
}

String _deviceSummary(ApiClient client, SharedPreferences prefs) {
  if (client.isMaster) return 'PC admin (master token)';
  return prefs.getString('device_name') ?? 'Paired device';
}

String _accessSummary(ApiClient client) {
  if (client.isMaster) return 'Master token · full access';
  final s = client.scopes;
  final parts = <String>[
    if (s.contains('view')) 'View',
    if (s.contains('send')) 'Control',
    if (s.contains('models')) 'Model',
    if (s.contains('admin')) 'Admin',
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
  });

  final ApiClient client;
  final SharedPreferences prefs;
  final String? hostname;
  final VoidCallback onClose;
  final VoidCallback onConnectionInfo;
  final void Function({String? url}) onGoToConnect;
  final VoidCallback onDisconnect;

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
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: BColor.accent, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.auto_awesome_rounded, size: 19, color: Colors.white),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('PocketHarness', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: BColor.text)),
                        const SizedBox(height: 2),
                        Text(
                          '${hostname ?? 'PC'} · $harness',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: BColor.dim),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: BColor.border),
            ListTile(
              dense: true,
              leading: const Icon(Icons.settings_outlined, size: 20, color: BColor.dim),
              title: const Text('Connection & access', style: TextStyle(fontSize: 14, color: BColor.text)),
              subtitle: Text(
                '${_deviceSummary(client, prefs)} · ${_accessSummary(client)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: BColor.dim),
              ),
              onTap: () {
                onClose();
                onConnectionInfo();
              },
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.dns_outlined, size: 20, color: BColor.dim),
              title: const Text('Change host / add host', style: TextStyle(fontSize: 14, color: BColor.text)),
              subtitle: Text(
                prettyBridgeAddress(client.baseUrl),
                style: const TextStyle(fontSize: 11.5, color: BColor.dim, fontFamily: 'monospace'),
              ),
              onTap: () {
                onClose();
                onGoToConnect();
              },
            ),
            const Divider(height: 1, color: BColor.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 2),
              child: Row(
                children: [
                  const Text(
                    'QUICK CONNECT',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BColor.muted, letterSpacing: 0.6),
                  ),
                  const Spacer(),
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
              child: hosts.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Text(
                        'Saved hosts appear here for one-tap switching. Open the connect screen to add one.',
                        style: TextStyle(fontSize: 12.5, height: 1.45, color: BColor.dim),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      children: [
                        for (final h in hosts)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              h.baseUrl == client.baseUrl ? Icons.check_circle_rounded : Icons.dns_outlined,
                              size: 20,
                              color: h.baseUrl == client.baseUrl ? BColor.green : BColor.dim,
                            ),
                            title: Text(h.label, style: const TextStyle(fontSize: 14, color: BColor.text)),
                            subtitle: Text(
                              h.address,
                              style: const TextStyle(fontSize: 11.5, color: BColor.dim, fontFamily: 'monospace'),
                            ),
                            onTap: () {
                              onClose();
                              if (h.baseUrl != client.baseUrl) onGoToConnect(url: h.address);
                            },
                          ),
                      ],
                    ),
            ),
            const Divider(height: 1, color: BColor.border),
            ListTile(
              leading: const Icon(Icons.logout_rounded, size: 20, color: BColor.red),
              title: const Text('Disconnect', style: TextStyle(fontSize: 14, color: BColor.red)),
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
            child: Text(label, style: const TextStyle(fontSize: 13, color: BColor.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, color: BColor.text),
            ),
          ),
        ],
      ),
    );
  }
}
