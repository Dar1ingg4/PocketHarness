import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../update_center.dart';
import '../updater.dart';

void _toast(BuildContext context, String text) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text)));
}

/// "Check for updates" from the menu: toasts when up to date, otherwise opens
/// the update dialog. The result also refreshes the app-wide update indicator.
Future<void> runUpdateCheck(BuildContext context, SharedPreferences prefs) async {
  if (kPlayBuild) {
    // Google Play builds are updated by the store, never by an in-app APK.
    _toast(context, 'Updates are installed automatically by Google Play');
    return;
  }
  _toast(context, 'Checking for updates…');
  final r = await UpdateCenter.instance.checkNow(prefs);
  if (!context.mounted) return;
  if (r.error != null) {
    _toast(context, r.error!);
    return;
  }
  if (r.release == null) {
    _toast(context, 'You have the latest version (${r.currentVersion})');
    return;
  }
  await showUpdateAvailable(context, release: r.release!, currentVersion: r.currentVersion);
}

String _plainNotes(String s) {
  return s
      .replaceAll('**', '')
      .replaceAll('`', '')
      .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
      .trim();
}

/// Update dialog: version info + release notes → download → system installer.
Future<void> showUpdateAvailable(
  BuildContext context, {
  required ReleaseInfo release,
  required String currentVersion,
}) async {
  final notes = _plainNotes(release.notes);
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: BColor.panel,
      title: Row(
        children: [
          Icon(Icons.system_update_rounded, size: 20, color: BColor.accent),
          SizedBox(width: 8),
          Expanded(
            child: Text('Update available', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PocketHarness ${release.version} is available. You have $currentVersion.',
              style: TextStyle(fontSize: 14, height: 1.4, color: BColor.text),
            ),
            if (release.apkSize > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Download size: ${formatBytes(release.apkSize)}',
                  style: TextStyle(fontSize: 12.5, color: BColor.dim),
                ),
              ),
            if (!release.hasApk)
              Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'This release has no APK attached. Open GitHub Releases to download it manually.',
                  style: TextStyle(fontSize: 12.5, height: 1.35, color: BColor.amber),
                ),
              ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text("What's new", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: BColor.dim)),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: SingleChildScrollView(
                  child: Text(notes, style: TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim)),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Later')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 42)),
          onPressed: release.hasApk ? () => Navigator.of(ctx).pop(true) : null,
          child: const Text('Update'),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return;
  await _downloadAndInstall(context, release);
}

Future<void> _downloadAndInstall(BuildContext context, ReleaseInfo release) async {
  final dirPath = await ApkInstaller.downloadsDir();
  final dir = Directory(dirPath ?? '${Directory.systemTemp.path}${Platform.pathSeparator}pocketharness_updates');
  try {
    if (!dir.existsSync()) dir.createSync(recursive: true);
  } catch (_) {}
  if (!context.mounted) return;
  final service = UpdateService();
  final result = await showDialog<_DownloadResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DownloadDialog(service: service, release: release, dir: dir),
  );
  service.close();
  if (!context.mounted || result == null) return;
  if (result.error != null) {
    _toast(context, result.error!);
    return;
  }
  final file = result.file!;
  final started = await ApkInstaller.installApk(file.path);
  if (!started && context.mounted) {
    final allow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: BColor.panel,
        title: const Text('Allow app installs', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        content: const Text(
          'Android needs your permission to install updates for PocketHarness. Open the settings, enable "Allow from this source", come back and tap Update again — the APK is already downloaded.',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(140, 42)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
    if (allow == true) await ApkInstaller.openInstallSettings();
  }
}

class _DownloadResult {
  const _DownloadResult({this.file, this.error});

  final File? file;
  final String? error;
}

class _DownloadDialog extends StatefulWidget {
  const _DownloadDialog({required this.service, required this.release, required this.dir});

  final UpdateService service;
  final ReleaseInfo release;
  final Directory dir;

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  int _received = 0;
  int? _total;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final file = await widget.service.downloadApk(
        widget.release,
        widget.dir,
        onProgress: (r, t) {
          if (!mounted) return;
          setState(() {
            _received = r;
            _total = t;
          });
        },
        isCancelled: () => _cancelled,
      );
      if (!mounted) return;
      Navigator.of(context).pop(_DownloadResult(file: file));
    } on UpdateException catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(_DownloadResult(error: e.message));
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop(const _DownloadResult(error: 'Download failed. Check the connection and try again.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    final progress = total != null && total > 0 ? (_received / total).clamp(0.0, 1.0) : null;
    final text = total != null && total > 0
        ? '${formatBytes(_received)} / ${formatBytes(total)}'
        : '${formatBytes(_received)} downloaded';
    return AlertDialog(
      backgroundColor: BColor.panel,
      title: Text('Downloading ${widget.release.tag}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: BColor.panelHi),
          ),
          const SizedBox(height: 10),
          Text(text, style: TextStyle(fontSize: 12.5, color: BColor.dim)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _cancelled = true;
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
