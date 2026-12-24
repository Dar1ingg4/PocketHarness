import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';

/// "Dec 28, 3:00 AM" — the reset time format Bionic uses on its Billing tab
/// (month short name, day, local 12-hour time).
String formatLimitReset(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return '';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h24 = dt.hour;
  final ampm = h24 < 12 ? 'AM' : 'PM';
  var h12 = h24 % 12;
  if (h12 == 0) h12 = 12;
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${L10n.t(months[dt.month - 1])} ${dt.day}, $h12:$mm $ampm';
}

/// 7330 -> "73.3% remaining", 10000 -> "100% remaining" (Bionic divides the
/// remaining basis points by 100).
String formatPercentRemaining(int basisPoints) {
  final pct = basisPoints.clamp(0, 10000) / 100.0;
  final s = pct == pct.roundToDouble() ? pct.toStringAsFixed(0) : pct.toStringAsFixed(1);
  return '$s% remaining';
}

/// Opens the Billing-style bottom sheet with the plan and the weekly limits.
Future<void> showLimitsSheet(BuildContext context, {required ApiClient client}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => LimitsSheet(client: client),
  );
}

/// Plan and usage limits of the harness account, laid out like the Billing
/// tab in Bionic's settings: "Billing account", "Your plan" and
/// "Usage limit" cards with the weekly limit bar and its reset time.
class LimitsSheet extends StatefulWidget {
  const LimitsSheet({super.key, required this.client});

  final ApiClient client;

  @override
  State<LimitsSheet> createState() => _LimitsSheetState();
}

class _LimitsSheetState extends State<LimitsSheet> {
  // Bionic's Billing tab palette (measured from the app); the light theme
  // flips the neutral overlays to dark ink so the cards stay readable.
  static bool get _light => BColor.isLight;
  static Color get _card => _light ? const Color(0xFFEDF0F3) : const Color(0xFF22272B);
  static Color get _track => _light ? const Color(0xFFDDE2E7) : const Color(0xFF272C31);
  static const _fill = Color(0xFF5C53F5);
  static Color get _sectionTitle => _light ? const Color(0xD91B2026) : const Color(0xD9FBFCFC);
  static Color get _label => _light ? const Color(0xAB1B2026) : const Color(0xABFFFFFF);
  static Color get _value => _light ? const Color(0xF01B2026) : const Color(0xF0FFFFFF);
  static Color get _hint => _light ? const Color(0x871B2026) : const Color(0x87FFFFFF);
  static Color get _pillBg => _light ? const Color(0x14000000) : const Color(0x26FFFFFF);
  static Color get _pillBorder => _light ? const Color(0x1F1B2026) : const Color(0x33FBFCFC);

  BillingInfo? _info;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool fresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final info = await widget.client.billing(fresh: fresh);
      if (!mounted) return;
      setState(() {
        _info = info;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the usage limits';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.84;
    return SafeArea(
      top: false,
      child: Container(
        key: const ValueKey('limits-sheet'),
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          color: BColor.panel,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(top: BorderSide(color: BColor.borderHi)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: BColor.borderHi, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 4, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Billing',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('limits-refresh'),
                    tooltip: tr(context, 'Refresh'),
                    icon: Icon(Icons.refresh_rounded, size: 20, color: BColor.dim),
                    onPressed: _loading ? null : () => _load(fresh: true),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Close'),
                    icon: Icon(Icons.close_rounded, size: 21, color: BColor.dim),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _info == null) {
      return const SizedBox(height: 150, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (_error != null) {
      return _LimitsMessage(
        icon: Icons.cloud_off_rounded,
        title: _error!,
        subtitle: 'The usage limits come from the PC gateway (view permission).',
        actionLabel: 'Retry',
        onAction: () => _load(fresh: true),
      );
    }
    final info = _info;
    if (info == null) return const SizedBox(height: 120);
    if (!info.supported) {
      return const _LimitsMessage(
        icon: Icons.toll_outlined,
        title: 'No usage limits for this harness',
        subtitle: 'This harness does not report a plan or weekly limits.',
      );
    }
    if (!info.available) {
      return _LimitsMessage(
        icon: Icons.hourglass_empty_rounded,
        title: 'No billing data yet',
        subtitle: 'The harness has not cached the account usage. Open Billing once in the harness on the PC, then refresh.',
        actionLabel: 'Refresh',
        onAction: () => _load(fresh: true),
      );
    }
    final limits = info.visibleLimits;
    final updated = info.generatedAt;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (info.accountType != null)
            _Section(
              title: null,
              child: _AccountCard(
                accountType: info.accountType!,
                organization: info.organization,
              ),
            ),
          if (info.plan != null)
            _Section(
              title: 'Your plan',
              child: _PlanCard(plan: info.plan!),
            ),
          if (limits.isNotEmpty)
            _Section(
              title: 'Usage limit',
              child: _UsageLimitsCard(limits: limits),
            ),
          if (updated != null)
            Padding(
              padding: const EdgeInsets.only(top: 14, left: 10),
              child: Text(
                'Updated ${formatAgo(updated.millisecondsSinceEpoch)}',
                key: const ValueKey('limits-updated'),
                style: TextStyle(fontSize: 12, color: BColor.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Section heading (14px medium, subdued) + its card, spaced like Bionic.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: title == null ? 6 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Text(
                title!,
                style: TextStyle(
                  fontSize: 14,
                  height: 18 / 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.14,
                  color: _LimitsSheetState._sectionTitle,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.accountType, this.organization});

  final String accountType;
  final String? organization;

  @override
  Widget build(BuildContext context) {
    final isOrg = accountType == 'organization';
    final label = isOrg ? ((organization != null && organization!.isNotEmpty) ? organization! : 'Organization') : 'Personal';
    return _Card(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Billing account',
                  style: TextStyle(fontSize: 13, height: 18 / 13, letterSpacing: -0.065, color: _LimitsSheetState._value),
                ),
                const SizedBox(height: 2),
                Text(
                  'Cloud inference requests are billed to your account.',
                  style: TextStyle(fontSize: 12, height: 16 / 12, color: _LimitsSheetState._label),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: _LimitsSheetState._pillBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _LimitsSheetState._pillBorder),
            ),
            child: Text(
              label,
              style: TextStyle(fontSize: 11, color: _LimitsSheetState._value),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final BillingPlan plan;

  @override
  Widget build(BuildContext context) {
    final price = plan.priceLabel;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plan.name,
            style: TextStyle(fontSize: 13, height: 18 / 13, letterSpacing: -0.065, color: _LimitsSheetState._value),
          ),
          if (price != null) ...[
            const SizedBox(height: 1),
            Text(
              price,
              style: TextStyle(fontSize: 12, height: 16 / 12, color: _LimitsSheetState._label),
            ),
          ],
        ],
      ),
    );
  }
}

class _UsageLimitsCard extends StatelessWidget {
  const _UsageLimitsCard({required this.limits});

  final List<UsageLimit> limits;

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < limits.length; i++) ...[
            if (i > 0) Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: BColor.border)),
            _LimitBlock(limit: limits[i]),
          ],
        ],
      ),
    );
  }
}

class _LimitBlock extends StatelessWidget {
  const _LimitBlock({required this.limit});

  final UsageLimit limit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (limit.isModelSpecific)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              limit.modelName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 16 / 12, color: _LimitsSheetState._label),
            ),
          ),
        if (limit.fiveHour != null)
          _LimitWindow(
            key: const ValueKey('limit-five-hour'),
            label: '5-hour usage limit',
            window: limit.fiveHour!,
          ),
        if (limit.fiveHour != null && limit.weekly != null)
          Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider(height: 1, color: BColor.border)),
        if (limit.weekly != null)
          _LimitWindow(
            key: const ValueKey('limit-weekly'),
            label: 'Weekly usage limit',
            window: limit.weekly!,
          ),
      ],
    );
  }
}

class _LimitWindow extends StatelessWidget {
  const _LimitWindow({super.key, required this.label, required this.window});

  final String label;
  final UsageWindow window;

  @override
  Widget build(BuildContext context) {
    final frac = (window.remainingBasisPoints / 10000).clamp(0.0, 1.0);
    final reset = formatLimitReset(window.resetsAtIso);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  height: 18 / 13,
                  letterSpacing: -0.065,
                  color: _LimitsSheetState._label,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              formatPercentRemaining(window.remainingBasisPoints),
              style: TextStyle(
                fontSize: 13,
                height: 18 / 13,
                letterSpacing: -0.065,
                fontFeatures: [FontFeature.tabularFigures()],
                color: _LimitsSheetState._value,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 6,
            color: _LimitsSheetState._track,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: frac,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: _LimitsSheetState._fill,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        if (reset.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Resets $reset',
            style: TextStyle(
              fontSize: 12,
              height: 16 / 12,
              fontFeatures: [FontFeature.tabularFigures()],
              color: _LimitsSheetState._hint,
            ),
          ),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _LimitsSheetState._card,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

class _LimitsMessage extends StatelessWidget {
  const _LimitsMessage({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 30, color: BColor.muted),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: BColor.text),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
