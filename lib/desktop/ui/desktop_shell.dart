import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../../widgets/brand_logo.dart';
import '../gateway_controller.dart';
import 'access_page.dart';
import 'connections_page.dart';
import 'desktop_kit.dart';
import 'desktop_nav.dart';
import 'harnesses_page.dart';
import 'logs_page.dart';
import 'overview_page.dart';
import 'pairing_page.dart';
import 'security_page.dart';
import 'settings_page.dart';

/// Left sidebar + the active page. The sidebar collapses to an icon rail on
/// narrow windows.
class DesktopShell extends StatefulWidget {
  const DesktopShell({super.key, required this.controller, required this.prefs});

  final GatewayController controller;
  final SharedPreferences prefs;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  DesktopSection _section = DesktopSection.overview;

  void _go(DesktopSection s) => setState(() => _section = s);

  void _toggleGateway() {
    final c = widget.controller;
    if (c.phase == GatewayPhase.stopped) {
      c.start();
    } else if (c.phase == GatewayPhase.running) {
      c.stop();
    }
  }

  Widget _page() {
    final c = widget.controller;
    switch (_section) {
      case DesktopSection.overview:
        return OverviewPage(controller: c, onNavigate: _go);
      case DesktopSection.connections:
        return ConnectionsPage(controller: c);
      case DesktopSection.pairing:
        return KeyedSubtree(key: ValueKey('pairing-${c.runEpoch}'), child: PairingPage(controller: c, onNavigate: _go));
      case DesktopSection.access:
        return AccessPage(controller: c);
      case DesktopSection.security:
        return SecurityPage(controller: c);
      case DesktopSection.harnesses:
        return HarnessesPage(controller: c, onNavigate: _go);
      case DesktopSection.logs:
        return KeyedSubtree(key: ValueKey('logs-${c.runEpoch}'), child: LogsPage(controller: c));
      case DesktopSection.settings:
        return SettingsPage(controller: c, prefs: widget.prefs);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        return Scaffold(
          backgroundColor: BColor.bg,
          body: LayoutBuilder(
            builder: (context, box) {
              final collapsed = box.maxWidth < 900;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Sidebar(
                    controller: c,
                    section: _section,
                    collapsed: collapsed,
                    onSelect: _go,
                    onStartStop: _toggleGateway,
                  ),
                  Container(width: 1, color: BColor.border),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: kPagePadding,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: kPageMaxWidth),
                          child: _page(),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _NavDef {
  const _NavDef(this.section, this.icon, this.label);
  final DesktopSection section;
  final IconData icon;
  final String label;
}

const List<_NavDef> _navDefs = [
  _NavDef(DesktopSection.overview, Icons.dashboard_outlined, 'Overview'),
  _NavDef(DesktopSection.connections, Icons.lan_outlined, 'Connections'),
  _NavDef(DesktopSection.pairing, Icons.qr_code_2_rounded, 'Pairing'),
  _NavDef(DesktopSection.access, Icons.devices_rounded, 'Access'),
  _NavDef(DesktopSection.security, Icons.lock_outline_rounded, 'Security'),
  _NavDef(DesktopSection.harnesses, Icons.terminal_rounded, 'Harnesses'),
  _NavDef(DesktopSection.logs, Icons.receipt_long_outlined, 'Logs'),
  _NavDef(DesktopSection.settings, Icons.tune_rounded, 'Settings'),
];

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.controller,
    required this.section,
    required this.collapsed,
    required this.onSelect,
    required this.onStartStop,
  });

  final GatewayController controller;
  final DesktopSection section;
  final bool collapsed;
  final ValueChanged<DesktopSection> onSelect;
  final VoidCallback onStartStop;

  @override
  Widget build(BuildContext context) {
    final pending = controller.pendingCount;
    final netIssue = controller.net?.variants.any((v) => v.enabled && v.state == 'unavailable') ?? false;
    final bridgeVersion = controller.health?.version;
    return Container(
      width: collapsed ? kSidebarRailWidth : kSidebarWidth,
      color: BColor.panel,
      child: Column(
        crossAxisAlignment: collapsed ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(collapsed ? 8 : 18, 18, collapsed ? 8 : 16, 4),
            child: collapsed
                ? Center(child: BrandLogo(size: 32))
                : Align(alignment: Alignment.centerLeft, child: BrandWideLogo(height: 44)),
          ),
          if (!collapsed)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 16, 12),
              child: Text(tr(context, 'Desktop console'), style: TextStyle(fontSize: 11, letterSpacing: 0.4, color: BColor.muted)),
            ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: collapsed ? 8 : 12),
            child: _GatewayBox(controller: controller, collapsed: collapsed, onStartStop: onStartStop),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(collapsed ? 8 : 12, 4, collapsed ? 8 : 12, 8),
              children: [
                for (final it in _navDefs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: _NavItem(
                      icon: it.icon,
                      label: tr(context, it.label),
                      active: section == it.section,
                      collapsed: collapsed,
                      badge: it.section == DesktopSection.access && pending > 0 ? '$pending' : null,
                      dot: it.section == DesktopSection.connections && netIssue ? BColor.amber : null,
                      onTap: () => onSelect(it.section),
                    ),
                  ),
              ],
            ),
          ),
          if (!collapsed)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 14, 14),
              child: Text(
                bridgeVersion == null || bridgeVersion.isEmpty ? 'PocketHarness Desktop' : 'PocketHarness Desktop · bridge $bridgeVersion',
                style: TextStyle(fontSize: 11, color: BColor.muted),
              ),
            ),
        ],
      ),
    );
  }
}

class _GatewayBox extends StatelessWidget {
  const _GatewayBox({required this.controller, required this.collapsed, required this.onStartStop});

  final GatewayController controller;
  final bool collapsed;
  final VoidCallback onStartStop;

  @override
  Widget build(BuildContext context) {
    final phase = controller.phase;
    final running = phase == GatewayPhase.running;
    final busy = phase == GatewayPhase.starting || phase == GatewayPhase.stopping;
    final color = running ? BColor.green : (busy ? BColor.amber : BColor.muted);
    final status = running
        ? '${tr(context, 'Running')} · :${controller.port}'
        : phase == GatewayPhase.starting
            ? tr(context, 'Starting…')
            : phase == GatewayPhase.stopping
                ? tr(context, 'Stopping…')
                : tr(context, 'Stopped');
    final action = Tooltip(
      message: running ? tr(context, 'Stop gateway') : tr(context, 'Start gateway'),
      child: SizedBox(
        width: 28,
        height: 28,
        child: IconButton(
          padding: EdgeInsets.zero,
          iconSize: 16,
          splashRadius: 16,
          onPressed: busy ? null : onStartStop,
          icon: busy
              ? SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: color))
              : Icon(running ? Icons.stop_rounded : Icons.play_arrow_rounded, color: running ? BColor.red : BColor.green),
        ),
      ),
    );
    if (collapsed) {
      return Tooltip(
        message: '${tr(context, 'Gateway')}: $status',
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: BColor.panelHi,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: BColor.border),
          ),
          child: Column(
            children: [
              Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(height: 4),
              action,
            ],
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 6, 9),
      decoration: BoxDecoration(
        color: BColor.panelHi,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: BColor.border),
      ),
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(context, 'Gateway'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.text)),
                Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: BColor.dim)),
              ],
            ),
          ),
          action,
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.collapsed,
    required this.onTap,
    this.badge,
    this.dot,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool collapsed;
  final VoidCallback onTap;
  final String? badge;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final content = Material(
      color: active ? BColor.accentSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        hoverColor: BColor.panelHi,
        onTap: onTap,
        child: Container(
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: active ? BColor.accent.withValues(alpha: 0.32) : Colors.transparent),
          ),
          child: Row(
            mainAxisAlignment: collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: active ? BColor.accent : BColor.dim),
              if (!collapsed) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: active ? FontWeight.w600 : FontWeight.w500, color: active ? BColor.text : BColor.dim),
                  ),
                ),
                if (dot != null) Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(color: BColor.amber, borderRadius: BorderRadius.circular(9)),
                    child: Text(badge!, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF1B1300))),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!collapsed) return content;
    return Tooltip(
      message: badge == null ? label : '$label ($badge)',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          content,
          if (badge != null || dot != null)
            Positioned(
              right: 6,
              top: 6,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: badge != null ? BColor.amber : dot, shape: BoxShape.circle, border: Border.all(color: BColor.panel, width: 1.5)),
              ),
            ),
        ],
      ),
    );
  }
}
