import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

import '../support.dart';
import '../theme.dart';
import 'l10n_text.dart';

/// Opens the "Thank the author" sheet with donation channels (when configured)
/// and the free ways to help the project.
///
/// [openUrl] and [loadChannels] are injectable for tests.
Future<void> showThankYouSheet(
  BuildContext context, {
  Future<bool> Function(Uri uri)? openUrl,
  Future<List<SupportChannel>> Function()? loadChannels,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ThankYouSheet(
      openUrl: openUrl ?? _launchExternal,
      loadChannels: loadChannels ?? loadSupportChannels,
    ),
  );
}

Future<bool> _launchExternal(Uri uri) async {
  try {
    return await launcher.launchUrl(uri, mode: launcher.LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

class ThankYouSheet extends StatefulWidget {
  const ThankYouSheet({
    super.key,
    required this.openUrl,
    required this.loadChannels,
  });

  final Future<bool> Function(Uri uri) openUrl;
  final Future<List<SupportChannel>> Function() loadChannels;

  @override
  State<ThankYouSheet> createState() => _ThankYouSheetState();
}

class _ThankYouSheetState extends State<ThankYouSheet> {
  List<SupportChannel> _channels = kDonationChannels;
  String? _copied;
  String? _error;
  Timer? _reset;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await widget.loadChannels();
    if (!mounted) return;
    setState(() => _channels = list);
  }

  Future<void> _open(String url) async {
    if (_error != null) setState(() => _error = null);
    final ok = await widget.openUrl(Uri.parse(url));
    if (!mounted) return;
    if (!ok) setState(() => _error = 'Could not open the link');
  }

  Future<void> _copyLink(String id, String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    _reset?.cancel();
    setState(() {
      _copied = id;
      _error = null;
    });
    _reset = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.86;
    return SafeArea(
      top: false,
      child: Container(
        key: const ValueKey('thank-you-sheet'),
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          color: BColor.panel,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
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
                  Icon(Icons.favorite_rounded, size: 19, color: BColor.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Thank the author',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
                    ),
                  ),
                  IconButton(
                    tooltip: tr(context, 'Close'),
                    icon: Icon(Icons.close_rounded, size: 21, color: BColor.dim),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'PocketHarness is free and open source (MIT). If it saves you time, you can say thanks:',
                      style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
                    ),
                    if (_channels.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _sectionTitle(context, 'Support the project'),
                      const SizedBox(height: 8),
                      for (final ch in _channels) ...[
                        _SupportTile(
                          key: ValueKey('support-channel-${ch.id}'),
                          icon: supportIcon(ch.icon),
                          title: ch.title,
                          subtitle: ch.subtitle,
                          trailing: Icon(Icons.open_in_new_rounded, size: 17, color: BColor.muted),
                          highlighted: true,
                          onTap: () => _open(ch.url),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                    const SizedBox(height: 16),
                    _sectionTitle(context, 'Free ways to help'),
                    const SizedBox(height: 8),
                    _SupportTile(
                      key: const ValueKey('support-star'),
                      icon: Icons.star_rounded,
                      title: 'Star on GitHub',
                      subtitle: 'A star helps other people find PocketHarness',
                      trailing: Icon(Icons.open_in_new_rounded, size: 17, color: BColor.muted),
                      onTap: () => _open(kRepoUrl),
                    ),
                    const SizedBox(height: 8),
                    _SupportTile(
                      key: const ValueKey('support-issue'),
                      icon: Icons.bug_report_rounded,
                      title: 'Report a bug or suggest an idea',
                      subtitle: 'Open an issue on GitHub',
                      trailing: Icon(Icons.open_in_new_rounded, size: 17, color: BColor.muted),
                      onTap: () => _open(kIssuesUrl),
                    ),
                    const SizedBox(height: 8),
                    _SupportTile(
                      key: const ValueKey('support-share'),
                      icon: _copied == 'share' ? Icons.check_rounded : Icons.share_rounded,
                      title: 'Tell a friend',
                      subtitle: _copied == 'share' ? 'Link copied' : 'Copy the project link',
                      trailing: Icon(
                        _copied == 'share' ? Icons.check_rounded : Icons.copy_rounded,
                        size: 17,
                        color: _copied == 'share' ? BColor.green : BColor.muted,
                      ),
                      onTap: () => _copyLink('share', kRepoUrl),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        key: const ValueKey('support-error'),
                        style: TextStyle(fontSize: 12.5, color: BColor.red),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Text(
      tr(context, text).toUpperCase(),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: BColor.muted, letterSpacing: 0.6),
    );
  }
}

class _SupportTile extends StatelessWidget {
  const _SupportTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final tint = highlighted ? BColor.accent : BColor.text;
    return Material(
      color: highlighted ? BColor.accent.withValues(alpha: 0.10) : BColor.panelHi,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: highlighted ? BColor.accent.withValues(alpha: 0.16) : BColor.chip,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: highlighted ? BColor.accent : BColor.text),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: tint),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 12, height: 1.3, color: BColor.dim),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
