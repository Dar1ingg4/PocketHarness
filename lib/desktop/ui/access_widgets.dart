import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import '../desktop_models.dart';
import '../gateway_controller.dart';
import 'desktop_kit.dart';
import 'error_text.dart';

/// Canonical scope order (matches ALL_SCOPES in bridge/auth.mjs).
const List<String> kAllScopeOrder = ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host'];

const List<String> kDefaultRequestScopes = ['view', 'send', 'models'];

const Map<String, List<String>> kScopePresets = {
  'View only': ['view'],
  'Control': ['view', 'send', 'models'],
  'Full access': ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host'],
};

bool sameScopeSet(Iterable<String> a, Iterable<String> b) {
  final sa = a.toSet();
  final sb = b.toSet();
  return sa.length == sb.length && sa.every(sb.contains);
}

List<String> orderedScopes(Iterable<String> selected) =>
    kAllScopeOrder.where(selected.contains).toList(growable: false);

class ScopeSelector extends StatelessWidget {
  const ScopeSelector({super.key, required this.scopes, required this.selected, required this.onChanged, this.enabled = true});

  final List<ScopeInfo> scopes;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final defs = scopes.isNotEmpty ? scopes : kAllScopeOrder.map((id) => ScopeInfo(id: id, label: id)).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final entry in kScopePresets.entries)
              _PresetButton(
                label: tr(context, entry.key),
                active: sameScopeSet(selected, entry.value),
                onTap: enabled ? () => onChanged(entry.value.toSet()) : null,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 2,
          children: [
            for (final def in defs)
              SizedBox(
                width: 290,
                child: _ScopeCheck(
                  id: def.id,
                  label: tr(context, def.label),
                  checked: selected.contains(def.id),
                  enabled: enabled,
                  onChanged: (on) {
                    final next = {...selected};
                    if (on) {
                      next.add(def.id);
                    } else {
                      next.remove(def.id);
                    }
                    onChanged(next);
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({required this.label, required this.active, this.onTap});

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? BColor.accentSoft : BColor.panelHi,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: active ? BColor.accent.withValues(alpha: 0.55) : BColor.border),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: onTap == null ? BColor.muted : (active ? BColor.accent : BColor.text),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScopeCheck extends StatelessWidget {
  const _ScopeCheck({required this.id, required this.label, required this.checked, required this.enabled, required this.onChanged});

  final String id;
  final String label;
  final bool checked;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: enabled ? () => onChanged(!checked) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: checked,
                onChanged: enabled ? (v) => onChanged(v ?? false) : null,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                activeColor: BColor.accent,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(id, style: monoStyle(size: 11.5, color: checked ? BColor.text : BColor.dim, weight: FontWeight.w600)),
                  Text(label, style: TextStyle(fontSize: 12, height: 1.3, color: BColor.dim)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingUi {
  _PendingUi(this.scopes, this.remember);
  final Set<String> scopes;
  bool remember;
}

/// Pending access requests: device, scope checkboxes
/// Pending access requests: device, scope checkboxes, remember toggle,
/// Allow and Deny. Shared by the Overview and Access pages.
class PendingRequestsPanel extends StatefulWidget {
  const PendingRequestsPanel({super.key, required this.controller});

  final GatewayController controller;

  @override
  State<PendingRequestsPanel> createState() => _PendingRequestsPanelState();
}

class _PendingRequestsPanelState extends State<PendingRequestsPanel> {
  final Map<String, _PendingUi> _ui = {};
  final Set<String> _busy = {};

  _PendingUi _uiFor(PendingRequest r) {
    final existing = _ui[r.id];
    if (existing != null) return existing;
    final defaults = {...kDefaultRequestScopes};
    if (r.isHostRequest) defaults.add('host');
    final ui = _PendingUi(defaults, true);
    _ui[r.id] = ui;
    return ui;
  }

  Future<void> _decide(PendingRequest r, _PendingUi ui, bool approve) async {
    if (_busy.contains(r.id)) return;
    setState(() => _busy.add(r.id));
    try {
      if (approve) {
        await widget.controller.approve(r.id, orderedScopes(ui.scopes), ui.remember);
        if (mounted) showDSnack(context, tr(context, 'Access granted'));
      } else {
        await widget.controller.deny(r.id);
        if (mounted) showDSnack(context, tr(context, 'Request denied'));
      }
      _ui.remove(r.id);
    } catch (e) {
      if (mounted) showDSnack(context, dError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = widget.controller.overview;
    final pending = overview?.activePending ?? const <PendingRequest>[];
    if (pending.isEmpty) return const SizedBox.shrink();
    final scopes = overview?.scopes ?? const <ScopeInfo>[];
    final ids = pending.map((p) => p.id).toSet();
    _ui.removeWhere((id, _) => !ids.contains(id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < pending.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _PendingCard(
            request: pending[i],
            scopes: scopes,
            ui: _uiFor(pending[i]),
            busy: _busy.contains(pending[i].id),
            onChanged: () => setState(() {}),
            onAllow: () => _decide(pending[i], _uiFor(pending[i]), true),
            onDeny: () => _decide(pending[i], _uiFor(pending[i]), false),
          ),
        ],
      ],
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.request,
    required this.scopes,
    required this.ui,
    required this.busy,
    required this.onChanged,
    required this.onAllow,
    required this.onDeny,
  });

  final PendingRequest request;
  final List<ScopeInfo> scopes;
  final _PendingUi ui;
  final bool busy;
  final VoidCallback onChanged;
  final VoidCallback onAllow;
  final VoidCallback onDeny;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (request.platform.isNotEmpty) request.platform,
      if (request.ip.isNotEmpty) request.ip,
      '${tr(context, 'requested')} ${formatAgo(request.createdAt)}',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: BColor.panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BColor.amber.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 10),
                child: Icon(Icons.person_add_alt_1_rounded, size: 19, color: BColor.amber),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.deviceName, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text)),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(meta, style: TextStyle(fontSize: 12.5, color: BColor.dim)),
                    ],
                  ],
                ),
              ),
              DStatusPill(label: tr(context, 'Waiting for approval'), color: BColor.amber, icon: Icons.hourglass_top_rounded),
            ],
          ),
          if (request.isHostRequest) ...[
            const SizedBox(height: 12),
            DNotice(
              icon: Icons.phonelink_setup_rounded,
              color: BColor.amber,
              text: tr(context, 'This device asks to work as a host: the PC agent will be able to control its screen, taps, input and shell.'),
            ),
          ],
          const SizedBox(height: 14),
          ScopeSelector(
            scopes: scopes,
            selected: ui.scopes,
            enabled: !busy,
            onChanged: (next) {
              ui.scopes
                ..clear()
                ..addAll(next);
              onChanged();
            },
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Switch(
                value: ui.remember,
                onChanged: busy
                    ? null
                    : (v) {
                    
                        ui.remember = v;
                        onChanged();
                      },
                activeThumbColor: Colors.white,
                activeTrackColor: BColor.accent,
                inactiveThumbColor: BColor.dim,
                inactiveTrackColor: BColor.chip,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(context, 'Remember this device'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: BColor.text)),
                    Text(
                      tr(context, 'The device gets its own key and signs in without the password next time.'),
                      style: TextStyle(fontSize: 12, height: 1.3, color: BColor.dim),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(onPressed: busy ? null : onDeny, child: Text(tr(context, 'Deny'))),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: busy ? null : onAllow,
                icon: busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_rounded, size: 17),
                label: Text(tr(context, 'Allow')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
