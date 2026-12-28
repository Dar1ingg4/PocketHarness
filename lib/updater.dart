// In-app updates: check the latest GitHub release, download the APK and hand
// it to Android's package installer through the native channel.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Latest published release of the project (GitHub Releases API shape).
/// Override with `--dart-define=PH_UPDATE_FEED=<url>` for testing.
const String kReleasesFeedUrl = String.fromEnvironment(
  'PH_UPDATE_FEED',
  defaultValue: 'https://api.github.com/repos/Dar1ingg4/PocketHarness/releases/latest',
);

/// Web page of the latest release (fallback when the APK cannot be installed).
const String kReleasesPageUrl = 'https://github.com/Dar1ingg4/PocketHarness/releases/latest';

/// Play Store builds are updated by Google Play itself: the in-app APK
/// updater is off and the `play` flavor has no "install unknown apps"
/// permission. Set with `--dart-define=PH_PLAY_BUILD=true`.
const bool kPlayBuild = bool.fromEnvironment('PH_PLAY_BUILD');

/// Parses "1.4.0", "v1.4.0", "1.4.0+11", "1.4.0-beta" into [major, minor, patch].
List<int> parseVersion(String raw) {
  var s = raw.trim();
  if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
  final plus = s.indexOf('+');
  if (plus >= 0) s = s.substring(0, plus);
  final dash = s.indexOf('-');
  if (dash >= 0) s = s.substring(0, dash);
  final parts = s.split('.');
  final out = <int>[];
  for (var i = 0; i < 3; i++) {
    out.add(i < parts.length ? (int.tryParse(parts[i].trim()) ?? 0) : 0);
  }
  return out;
}

/// -1 when [a] < [b], 0 when equal, 1 when [a] > [b].
int compareVersions(String a, String b) {
  final pa = parseVersion(a);
  final pb = parseVersion(b);
  for (var i = 0; i < 3; i++) {
    if (pa[i] != pb[i]) return pa[i] < pb[i] ? -1 : 1;
  }
  return 0;
}

bool isNewerVersion(String latest, String current) => compareVersions(latest, current) > 0;

class ReleaseInfo {
  const ReleaseInfo({
    required this.version,
    required this.tag,
    this.name = '',
    this.notes = '',
    this.apkUrl = '',
    this.apkName = '',
    this.apkSize = 0,
    this.publishedAt = '',
  });

  /// Version without the leading `v` (e.g. "1.5.0").
  final String version;
  final String tag;
  final String name;

  /// Release notes (Markdown from the GitHub release body).
  final String notes;
  final String apkUrl;
  final String apkName;
  final int apkSize;
  final String publishedAt;

  bool get hasApk => apkUrl.isNotEmpty;

  /// Compact JSON form used to cache the last found update between launches.
  Map<String, dynamic> toJson() => {
        'version': version,
        'tag': tag,
        'name': name,
        'notes': notes,
        'apk_url': apkUrl,
        'apk_name': apkName,
        'apk_size': apkSize,
        'published_at': publishedAt,
      };

  factory ReleaseInfo.fromJson(Map<String, dynamic> j) => ReleaseInfo(
        version: (j['version'] ?? '').toString(),
        tag: (j['tag'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        apkUrl: (j['apk_url'] ?? '').toString(),
        apkName: (j['apk_name'] ?? '').toString(),
        apkSize: j['apk_size'] is num ? (j['apk_size'] as num).toInt() : 0,
        publishedAt: (j['published_at'] ?? '').toString(),
      );

  factory ReleaseInfo.fromGitHubJson(Map<String, dynamic> j) {
    final tag = (j['tag_name'] ?? '').toString();
    final assets = ((j['assets'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    Map<String, dynamic>? apk;
    for (final a in assets) {
      final n = (a['name'] ?? '').toString().toLowerCase();
      if (n.endsWith('.apk')) {
        apk = a;
        break;
      }
    }
    return ReleaseInfo(
      version: tag.replaceFirst(RegExp(r'^[vV]'), ''),
      tag: tag,
      name: (j['name'] ?? '').toString(),
      notes: (j['body'] ?? '').toString(),
      apkUrl: apk?['browser_download_url']?.toString() ?? '',
      apkName: apk?['name']?.toString() ?? '',
      apkSize: apk?['size'] is num ? (apk!['size'] as num).toInt() : 0,
      publishedAt: (j['published_at'] ?? '').toString(),
    );
  }
}

class UpdateException implements Exception {
  UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Result of one update check.
class UpdateCheckResult {
  const UpdateCheckResult({this.release, this.currentVersion = '', this.error});

  final ReleaseInfo? release;
  final String currentVersion;
  final String? error;

  bool get hasUpdate => release != null;
}

/// Asks GitHub Releases for the latest version and compares it with the
/// installed app. Never throws: failures come back in [UpdateCheckResult.error].
Future<UpdateCheckResult> checkForUpdates({String? currentVersion}) async {
  final ver = currentVersion ?? await UpdateService.currentVersion();
  final service = UpdateService();
  try {
    final rel = await service.latestRelease();
    if (rel != null && isNewerVersion(rel.version, ver)) {
      return UpdateCheckResult(release: rel, currentVersion: ver);
    }
    return UpdateCheckResult(currentVersion: ver);
  } on UpdateException catch (e) {
    return UpdateCheckResult(currentVersion: ver, error: e.message);
  } catch (_) {
    return UpdateCheckResult(currentVersion: ver, error: 'Update check failed. Check the internet connection.');
  } finally {
    service.close();
  }
}

/// Makes a safe file name for a downloaded APK.
String sanitizeApkName(String raw) {
  var base = raw.split(RegExp(r'[\\/]')).last;
  base = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (base.isEmpty || base == '.' || base == '..') base = 'pocket-harness';
  final lower = base.toLowerCase();
  return lower.endsWith('.apk') ? lower : '$lower.apk';
}

/// Talks to the releases feed and downloads the APK.
class UpdateService {
  UpdateService({http.Client? client, String? feedUrl})
      : _http = client ?? http.Client(),
        feedUrl = feedUrl ?? kReleasesFeedUrl;

  final http.Client _http;
  final String feedUrl;

  /// Installed app version without the build number ("1.5.0").
  static Future<String> currentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version.isEmpty ? '0.0.0' : info.version;
    } catch (_) {
      return '0.0.0';
    }
  }

  /// Latest published release; null when the project has no releases yet (404).
  Future<ReleaseInfo?> latestRelease() async {
    http.Response res;
    try {
      res = await _http.get(
        Uri.parse(feedUrl),
        headers: {'Accept': 'application/vnd.github+json', 'User-Agent': 'PocketHarness'},
      ).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw UpdateException('Update server did not respond. Check the internet connection.');
    } on SocketException {
      throw UpdateException('No internet connection to check for updates.');
    } on HttpException catch (e) {
      throw UpdateException('Update check failed: ${e.message}');
    }
    if (res.statusCode == 404) return null;
    if (res.statusCode == 403 || res.statusCode == 429) {
      throw UpdateException('GitHub rate limit reached. Try again in a few minutes.');
    }
    if (res.statusCode != 200) {
      throw UpdateException('Update check failed (HTTP ${res.statusCode}).');
    }
    Map<String, dynamic>? j;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) j = decoded;
    } catch (_) {}
    if (j == null) throw UpdateException('Unexpected response from the update server.');
    final rel = ReleaseInfo.fromGitHubJson(j);
    if (rel.version.isEmpty) throw UpdateException('Unexpected response from the update server.');
    return rel;
  }

  /// File where the APK of [rel] is stored inside [dir].
  File apkFile(ReleaseInfo rel, Directory dir) {
    final name = sanitizeApkName(rel.apkName.isNotEmpty ? rel.apkName : 'pocket-harness-${rel.version}.apk');
    return File('${dir.path}${Platform.pathSeparator}$name');
  }

  /// Already downloaded APK for [rel] (same size as the release asset), or null.
  File? cachedApk(ReleaseInfo rel, Directory dir) {
    final f = apkFile(rel, dir);
    try {
      if (!f.existsSync()) return null;
      final size = f.lengthSync();
      if (size < 1024) return null;
      if (rel.apkSize > 0 && size != rel.apkSize) return null;
      return f;
    } catch (_) {
      return null;
    }
  }

  /// Downloads the release APK into [dir] (unless already cached) and reports
  /// progress via [onProgress] (bytes received, total bytes or null).
  Future<File> downloadApk(
    ReleaseInfo rel,
    Directory dir, {
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (rel.apkUrl.isEmpty) throw UpdateException('This release has no APK attached.');
    final cached = cachedApk(rel, dir);
    if (cached != null) {
      onProgress?.call(cached.lengthSync(), rel.apkSize > 0 ? rel.apkSize : cached.lengthSync());
      return cached;
    }
    final uri = Uri.tryParse(rel.apkUrl);
    if (uri == null || !uri.hasScheme) throw UpdateException('The release APK link is not valid.');
    final req = http.Request('GET', uri);
    req.headers['User-Agent'] = 'PocketHarness';
    http.StreamedResponse resp;
    try {
      resp = await _http.send(req).timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw UpdateException('Download server did not respond.');
    } on SocketException {
      throw UpdateException('No internet connection to download the update.');
    } on HttpException catch (e) {
      throw UpdateException('Download failed: ${e.message}');
    }
    if (resp.statusCode != 200) {
      throw UpdateException('Download failed (HTTP ${resp.statusCode}).');
    }
    final file = apkFile(rel, dir);
    final tmp = File('${file.path}.part');
    final sink = tmp.openWrite();
    var received = 0;
    final total = resp.contentLength != null && resp.contentLength! > 0
        ? resp.contentLength
        : (rel.apkSize > 0 ? rel.apkSize : null);
    try {
      await for (final chunk in resp.stream.timeout(const Duration(seconds: 60))) {
        if (isCancelled?.call() ?? false) {
          throw UpdateException('Download cancelled.');
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.close();
    } catch (e) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (_) {}
      if (e is UpdateException) rethrow;
      throw UpdateException('Download interrupted. Check the connection and try again.');
    }
    if (received < 1024 || (total != null && total > 0 && received != total)) {
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (_) {}
      throw UpdateException('The downloaded file is incomplete. Try again.');
    }
    try {
      if (file.existsSync()) file.deleteSync();
      tmp.renameSync(file.path);
    } catch (_) {
      throw UpdateException('Could not save the update file.');
    }
    return file;
  }

  void close() => _http.close();
}

/// Native bridge (MainActivity.kt) that starts Android's package installer.
class ApkInstaller {
  static const MethodChannel _ch = MethodChannel('dev.pocketharness.app/installer');

  /// Directory in app-specific external storage for downloaded APKs.
  static Future<String?> downloadsDir() async {
    try {
      return await _ch.invokeMethod<String>('downloadsDir');
    } catch (_) {
      return null;
    }
  }

  /// Whether Android lets this app prompt to install packages.
  static Future<bool> canInstall() async {
    try {
      return await _ch.invokeMethod<bool>('canInstall') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system "Install unknown apps" screen for this app.
  static Future<bool> openInstallSettings() async {
    try {
      return await _ch.invokeMethod<bool>('openInstallSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Starts the system installer for the APK at [path]. Returns false when the
  /// "install unknown apps" permission is missing (call [openInstallSettings]).
  static Future<bool> installApk(String path) async {
    try {
      return await _ch.invokeMethod<bool>('installApk', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
