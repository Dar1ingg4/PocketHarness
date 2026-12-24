import 'package:flutter/material.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import '../app_role.dart';
import '../main.dart' show StartGate;
import '../theme.dart';
import '../widgets/brand_logo.dart';
import '../widgets/l10n_text.dart';

/// First screen of the app: is this phone controlling a PC ("user") or is it
/// being used from the PC by an AI agent ("host")? Also reachable later from
/// the menus ("Change role").
class RoleScreen extends StatefulWidget {
  const RoleScreen({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  AppRole? _current;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _current = AppRoleController.parse(widget.prefs.getString(AppRoleController.kRoleKey));
  }

  Future<void> _choose(AppRole role) async {
    if (_busy) return;
    setState(() => _busy = true);
    await AppRoleController.setRole(widget.prefs, role);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => StartGate(prefs: widget.prefs)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      key: const Key('role-screen'),
      backgroundColor: BColor.bg,
      appBar: canPop
          ? AppBar(
              backgroundColor: BColor.bg,
              elevation: 0,
              scrolledUnderElevation: 0,
              title: const Text('Role', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: BrandWideLogo(height: 84)),
                  const SizedBox(height: 20),
                  Text(
                    'How do you want to use PocketHarness?',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: BColor.text),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose a role. You can switch at any time in the menu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13.5, height: 1.4, color: BColor.dim),
                  ),
                  const SizedBox(height: 22),
                  _RoleCard(
                    key: const Key('role-user'),
                    icon: Icons.settings_remote_rounded,
                    title: 'Control my PC',
                    description:
                        'Connect to a PC running PocketHarness and drive your AI agent from this phone: chats, models, queue, attachments and more.',
                    selected: _current == AppRole.user,
                    onTap: _busy ? null : () => _choose(AppRole.user),
                  ),
                  const SizedBox(height: 12),
                  _RoleCard(
                    key: const Key('role-host'),
                    icon: Icons.screen_share_rounded,
                    title: 'Use this phone from my PC',
                    description:
                        'Let the AI agent on your PC see this phone\'s screen, tap and type, run shell commands and open apps. You stay in control and can stop hosting at any time.',
                    selected: _current == AppRole.host,
                    onTap: _busy ? null : () => _choose(AppRole.host),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(Icons.verified_user_outlined, size: 16, color: BColor.muted),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Host mode explains every Android permission before turning it on. Commands come only from the PC you paired with, and the connection is started by this phone.',
                          style: TextStyle(fontSize: 12, height: 1.45, color: BColor.muted),
                        ),
                      ),
                    ],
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

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final border = selected ? BColor.accent : BColor.border;
    return Material(
      color: BColor.panel,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: selected ? 1.6 : 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: BColor.accentSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 24, color: BColor.accent),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: BColor.text)),
                    const SizedBox(height: 5),
                    Text(description, style: TextStyle(fontSize: 13, height: 1.42, color: BColor.dim)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Icon(
                  selected ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
                  size: 22,
                  color: selected ? BColor.accent : BColor.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
