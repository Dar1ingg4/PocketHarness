import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/updater.dart';

Future<HttpServer> _startServer(Future<void> Function(HttpRequest) onReq) async {
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  s.listen((r) async {
    try {
      await onReq(r);
    } catch (_) {
      try {
        r.response.statusCode = 500;
        await r.response.close();
      } catch (_) {}
    }
  });
  return s;
}

void main() {
  setUpAll(() {
    // flutter_test installs a mock HttpClient for widget tests; these tests use
    // a real loopback server instead.
    HttpOverrides.global = null;
  });

  group('versions', () {
    test('parseVersion accepts tag, build metadata and pre-release suffixes', () {
      expect(parseVersion('1.4.0'), [1, 4, 0]);
      expect(parseVersion('v1.5.0'), [1, 5, 0]);
      expect(parseVersion('1.4.0+11'), [1, 4, 0]);
      expect(parseVersion('2.0.1-beta'), [2, 0, 1]);
      expect(parseVersion('1.2'), [1, 2, 0]);
      expect(parseVersion('bad'), [0, 0, 0]);
      expect(parseVersion(''), [0, 0, 0]);
    });

    test('compareVersions / isNewerVersion', () {
      expect(compareVersions('1.4.0', '1.4.0'), 0);
      expect(compareVersions('1.5.0', '1.4.0'), 1);
      expect(compareVersions('1.4.0', '1.5.0'), -1);
      expect(compareVersions('1.10.0', '1.9.9'), 1);
      expect(compareVersions('2.0.0', '10.0.0'), -1);
      expect(isNewerVersion('v1.5.0', '1.4.0'), isTrue);
      expect(isNewerVersion('1.4.0', '1.4.0'), isFalse);
      expect(isNewerVersion('1.3.9', '1.4.0'), isFalse);
    });
  });

  group('ReleaseInfo', () {
    test('parses GitHub release JSON and picks the APK asset', () {
      final rel = ReleaseInfo.fromGitHubJson({
        'tag_name': 'v1.5.0',
        'name': 'PocketHarness 1.5.0',
        'body': '**Notes** here',
        'published_at': '2026-12-22T00:00:00Z',
        'assets': [
          {'name': 'checksums.txt', 'browser_download_url': 'https://example.com/checksums.txt', 'size': 10},
          {
            'name': 'pocket-harness-1.5.0.apk',
            'browser_download_url': 'https://example.com/a.apk',
            'size': 123456789,
          },
        ],
      });
      expect(rel.version, '1.5.0');
      expect(rel.tag, 'v1.5.0');
      expect(rel.apkUrl, 'https://example.com/a.apk');
      expect(rel.apkName, 'pocket-harness-1.5.0.apk');
      expect(rel.apkSize, 123456789);
      expect(rel.hasApk, isTrue);
      expect(rel.notes, '**Notes** here');
    });

    test('release without an APK asset', () {
      final rel = ReleaseInfo.fromGitHubJson({'tag_name': '1.5.0', 'assets': []});
      expect(rel.version, '1.5.0');
      expect(rel.hasApk, isFalse);
    });

    test('sanitizeApkName strips paths and odd characters', () {
      expect(sanitizeApkName('pocket-harness-1.5.0.apk'), 'pocket-harness-1.5.0.apk');
      expect(sanitizeApkName('../../evil name!.APK'), 'evil_name_.apk');
      expect(sanitizeApkName('update'), 'update.apk');
      expect(sanitizeApkName('..'), 'pocket-harness.apk');
    });
  });

  group('UpdateService.latestRelease', () {
    test('parses a release, maps 404 to null and reports HTTP errors', () async {
      final server = await _startServer((r) async {
        switch (r.uri.path) {
          case '/latest':
            r.response.headers.contentType = ContentType.json;
            r.response.write(jsonEncode({
              'tag_name': 'v9.9.9',
              'name': 'PocketHarness 9.9.9',
              'body': 'Big release',
              'assets': [
                {'name': 'pocket-harness-9.9.9.apk', 'browser_download_url': 'http://127.0.0.1/a.apk', 'size': 42},
              ],
            }));
          case '/missing':
            r.response.statusCode = 404;
          case '/limited':
            r.response.statusCode = 403;
          default:
            r.response.statusCode = 500;
        }
        await r.response.close();
      });
      addTearDown(server.close);
      final base = 'http://127.0.0.1:${server.port}';

      final rel = await UpdateService(feedUrl: '$base/latest').latestRelease();
      expect(rel, isNotNull);
      expect(rel!.version, '9.9.9');
      expect(rel.name, 'PocketHarness 9.9.9');
      expect(rel.notes, 'Big release');
      expect(rel.apkUrl, 'http://127.0.0.1/a.apk');
      expect(rel.apkSize, 42);

      expect(await UpdateService(feedUrl: '$base/missing').latestRelease(), isNull);
      await expectLater(UpdateService(feedUrl: '$base/limited').latestRelease(), throwsA(isA<UpdateException>()));
      await expectLater(UpdateService(feedUrl: '$base/boom').latestRelease(), throwsA(isA<UpdateException>()));
    });
  });

  group('UpdateService.downloadApk', () {
    test('downloads with progress, verifies size, reuses the cached file and cancels', () async {
      final data = List<int>.generate(300 * 1024, (i) => i & 0xff);
      var hits = 0;
      var fail = false;
      final server = await _startServer((r) async {
        hits++;
        if (fail) {
          r.response.statusCode = 500;
          await r.response.close();
          return;
        }
        r.response.headers.contentType = ContentType.binary;
        r.response.contentLength = data.length;
        r.response.add(data);
        await r.response.close();
      });
      addTearDown(server.close);
      final base = 'http://127.0.0.1:${server.port}';
      final dir = await Directory.systemTemp.createTemp('ph_update_test_');
      addTearDown(() async {
        if (dir.existsSync()) await dir.delete(recursive: true);
      });
      final rel = ReleaseInfo(
        version: '9.9.9',
        tag: 'v9.9.9',
        apkUrl: '$base/apk',
        apkName: 'pocket-harness-9.9.9.apk',
        apkSize: data.length,
      );
      final svc = UpdateService(feedUrl: '$base/latest');
      addTearDown(svc.close);

      final progress = <List<int?>>[];
      final file = await svc.downloadApk(rel, dir, onProgress: (r, t) => progress.add([r, t]));
      expect(file.existsSync(), isTrue);
      expect(file.path.endsWith('pocket-harness-9.9.9.apk'), isTrue);
      expect(file.lengthSync(), data.length);
      expect(file.readAsBytesSync(), data);
      expect(progress, isNotEmpty);
      expect(progress.last[0], data.length);
      expect(progress.last[1], data.length);
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i][0]! >= progress[i - 1][0]!, isTrue);
      }
      expect(File('${file.path}.part').existsSync(), isFalse);
      expect(hits, 1);

      // Second call reuses the cached APK without touching the network.
      final again = await svc.downloadApk(rel, dir);
      expect(again.path, file.path);
      expect(hits, 1);

      // A stale file of the wrong size is not treated as a cache hit.
      File(file.path).writeAsBytesSync([1, 2, 3, 4, 5]);
      expect(svc.cachedApk(rel, dir), isNull);

      // Cancellation removes the partial download.
      await expectLater(
        svc.downloadApk(rel, dir, isCancelled: () => true),
        throwsA(isA<UpdateException>()),
      );
      expect(File('${file.path}.part').existsSync(), isFalse);

      // HTTP error -> UpdateException.
      fail = true;
      await expectLater(svc.downloadApk(rel, dir), throwsA(isA<UpdateException>()));
    });

    test('rejects a release without an APK link', () async {
      final svc = UpdateService(feedUrl: 'http://127.0.0.1:1/none');
      addTearDown(svc.close);
      final dir = await Directory.systemTemp.createTemp('ph_update_test_');
      addTearDown(() async {
        if (dir.existsSync()) await dir.delete(recursive: true);
      });
      await expectLater(
        svc.downloadApk(const ReleaseInfo(version: '1.0.0', tag: 'v1.0.0'), dir),
        throwsA(isA<UpdateException>()),
      );
    });
  });
}
