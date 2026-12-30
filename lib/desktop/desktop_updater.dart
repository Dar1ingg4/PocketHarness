// Desktop in-app updates: check the latest GitHub release, pick the installer
// for this platform, download it and start it.
//
// Windows: PocketHarness-Setup-<version>.exe (Inno Setup) runs silently
// (/VERYSILENT /SUPPRESSMSGBOXES /NORESTART) and the app exits so the files can
// be replaced. Linux / macOS: the release archive is downloaded and its folder
// is opened, with the archive path shown in Settings.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../updater.dart' show compareVersions, kReleasesFeedUrl;

/// One newer release found on GitHub (desktop flavour).
class DesktopRelease {
  const DesktopRelease({
    required this.version,
    required this.tag,
    this.notes = '',
    this.assetUrl = '',
    this.assetName = '',
    this.pageUrl = '',
  });

  /// Version without the leading `v` (e.g. "2.7.0").
  final String version;
  final String tag;
  final String notes;

  /// Direct download of the installer / archive for this platform ('' when
  /// the release has no asset for it).
  final String assetUrl;
  final String assetName;

  /// The GitHub release page, used as a fallback.
  final String pageUrl;

  bool get hasAsset => assetUrl.isNotEmpty && assetName.isNotEmpty;
}

enum DesktopUpdatePhase { idle, checking, upToDate, available, downloading, downloaded, error }

/// Picks the desktop asset of a GitHub release JSON:
/// Windows -> `PocketHarness-Setup-*.exe`, Linux -> `*-linux*.tar.gz`,
/// macOS -> `*-macos*.zip` (or `.dmg`). Returns null when the release is not
/// newer than [currentVersion].
DesktopRelease? pickDesktopRelease(
  Map<String, dynamic> json, {
  required String currentVersion,
  String? platformName,
  String pageUrl = '',
}) {
  final tag = '${json['tag_name'] ?? ''}';
  var ver = tag.startsWith('v') || tag.startsWith('V') ? tag.substring(1) : tag;
  if (ver.isEmpty) return null;
  if (compareVersions(ver, currentVersion) <= 0) return null;
  final os = platformName ?? Platform.operatingSystem;
  final assets = (json['assets'] is List) ? (json['assets'] as List) : const [];
  String url = '';
  String name = '';
  for (final raw in assets) {
    if (raw is! Map) continue;
    final n = '${raw['name'] ?? ''}';
    final u = '${raw['browser_download_url'] ?? ''}';
    if (n.isEmpty || u.isEmpty) continue;
    final lower = n.toLowerCase();
    final match = os == 'windows'
        ? (lower.endsWith('.exe') && lower.contains('setup'))
        : os == 'macos'
            ? ((lower.endsWith('.zip') || lower.endsWith('.dmg')) && lower.contains('macos'))
            : ((lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) && lower.contains('linux'));
    if (match) {
      url = u;
      name = n;
      break;
    }
  }
  return DesktopRelease(
    version: ver,
    tag: tag,
    notes: '${json['body'] ?? ''}',
    assetUrl: url,
    assetName: name,
    pageUrl: pageUrl,
  );
}

class DesktopUpdater extends ChangeNotifier {
  DesktopUpdater._();

  static final DesktopUpdater instance = DesktopUpdater._();

  DesktopUpdatePhase phase = DesktopUpdatePhase.idle;
  String currentVersion = '';
  DesktopRelease? release;
  String? error;
  double progress = 0;
  String? downloadedPath;

  bool get supported => Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  bool get busy => phase == DesktopUpdatePhase.checking || phase == DesktopUpdatePhase.downloading;

  Future<void> initVersion() async {
    if (currentVersion.isNotEmpty) return;
    try {
      final info = await PackageInfo.fromPlatform();
      currentVersion = info.version;
      notifyListeners();
    } catch (_) {}
  }

  /// Checks GitHub Releases. Never throws: failures land in [error].
  Future<void> check() async {
    if (busy) return;
    await initVersion();
    phase = DesktopUpdatePhase.checking;
    error = null;
    notifyListeners();
    try {
      const page = 'https://github.com/Dar1ingg4/PocketHarness/releases/latest';
      final res = await http.get(
        Uri.parse(kReleasesFeedUrl),
        headers: const {'Accept': 'application/vnd.github+json', 'User-Agent': 'PocketHarness-Desktop'},
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
      final j = jsonDecode(res.body);
      if (j is! Map) throw 'Unexpected release feed';
      final found = pickDesktopRelease(
        Map<String, dynamic>.from(j),
        currentVersion: currentVersion,
        pageUrl: '${j['html_url'] ?? page}',
      );
      release = found;
      phase = found == null ? DesktopUpdatePhase.upToDate : DesktopUpdatePhase.available;
    } catch (e) {
      error = '$e';
      phase = DesktopUpdatePhase.error;
    }
    notifyListeners();
  }

  /// Downloads the installer/archive and starts the install.
  Future<void> downloadAndInstall() async {
    final r = release;
    if (r == null || busy) return;
    if (!r.hasAsset) {
      error = 'This release has no installer for this platform';
      phase = DesktopUpdatePhase.error;
      notifyListeners();
      return;
    }
    phase = DesktopUpdatePhase.downloading;
    error = null;
    progress = 0;
    notifyListeners();
    try {
      final dir = await Directory.systemTemp.createTemp('pocketharness-update-');
      final file = File('${dir.path}${Platform.pathSeparator}${r.assetName}');
      final client = http.Client();
      try {
        final req = http.Request('GET', Uri.parse(r.assetUrl));
        req.headers['User-Agent'] = 'PocketHarness-Desktop';
        final resp = await client.send(req).timeout(const Duration(seconds: 60));
        if (resp.statusCode != 200) throw 'HTTP ${resp.statusCode}';
        final total = resp.contentLength ?? 0;
        var got = 0;
        final sink = file.openWrite();
        try {
          await for (final chunk in resp.stream.timeout(const Duration(seconds: 60))) {
            sink.add(chunk);
            got += chunk.length;
            if (total > 0) {
              final p = got / total;
              if (p - progress >= 0.01) {
                progress = p.clamp(0.0, 1.0);
                notifyListeners();
              }
            }
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
      } finally {
        client.close();
      }
      progress = 1;
      downloadedPath = file.path;

      if (Platform.isWindows) {
        // Inno Setup: silent install; the installer closes the running app.
        await Process.start(
          file.path,
          const ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART'],
          mode: ProcessStartMode.detached,
        );
        phase = DesktopUpdatePhase.downloaded;
        notifyListeners();
        await Future<void>.delayed(const Duration(milliseconds: 700));
        exit(0);
      }

      // Linux / macOS: open the folder with the downloaded archive.
      try {
        if (Platform.isMacOS) {
          await Process.run('open', ['-R', file.path]);
        } else {
          await Process.run('xdg-open', [dir.path]);
        }
      } catch (_) {}
      phase = DesktopUpdatePhase.downloaded;
    } catch (e) {
      error = '$e';
      phase = DesktopUpdatePhase.error;
    }
    notifyListeners();
  }
}
