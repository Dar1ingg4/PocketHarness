import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/l10n.dart';
import 'package:pocket_harness/link_target.dart';

const _base = 'http://10.0.2.2:8787';

LinkTarget _classify(String? href, {String? cwd}) => classifyLink(
      href,
      gatewayBaseUrl: _base,
      workingDirectory: cwd,
    );

void main() {
  group('classifyLink: external links', () {
    test('http and https links go to the browser', () {
      final t = _classify('https://example.com/docs?q=1#top');
      expect(t.kind, LinkTargetKind.external);
      expect(t.url, 'https://example.com/docs?q=1#top');
      expect(t.isFile, isFalse);

      final h = _classify('http://example.com');
      expect(h.kind, LinkTargetKind.external);
      expect(h.url, 'http://example.com');
    });

    test('mailto, tel and other schemes are external too', () {
      expect(_classify('mailto:me@example.com').kind, LinkTargetKind.external);
      expect(_classify('tel:+123').kind, LinkTargetKind.external);
      expect(_classify('ftp://host/file').kind, LinkTargetKind.external);
      expect(_classify('vscode://file/C:/x/y.txt').kind, LinkTargetKind.external);
    });

    test('a web link on another host that looks like a gateway path is external', () {
      final t = _classify('http://evil.example/api/projects/p1/files/k1');
      expect(t.kind, LinkTargetKind.external);
      expect(t.url, 'http://evil.example/api/projects/p1/files/k1');
    });

    test('empty hrefs and in-page anchors are ignored', () {
      expect(_classify(null).kind, LinkTargetKind.ignore);
      expect(_classify('').kind, LinkTargetKind.ignore);
      expect(_classify('   ').kind, LinkTargetKind.ignore);
      expect(_classify('#section').kind, LinkTargetKind.ignore);
    });
  });

  group('classifyLink: files the gateway serves', () {
    test('gateway path forms are recognised as gateway files', () {
      final a = _classify('/api/projects/p1/files/k1');
      expect(a.kind, LinkTargetKind.gatewayFile);
      expect(a.projectId, 'p1');
      expect(a.storeKey, 'k1');
      expect(a.gatewayPath, '/api/projects/p1/files/k1');
      expect(a.fileName, 'k1');

      final b = _classify('$_base/api/projects/no-project/files/abc123');
      expect(b.kind, LinkTargetKind.gatewayFile);
      expect(b.projectId, 'no-project');
      expect(b.storeKey, 'abc123');

      final c = _classify('$_base/api/projects/p1/files/k2?x=1');
      expect(c.kind, LinkTargetKind.gatewayFile);
      expect(c.storeKey, 'k2');

      final d = _classify('/api/projects/p%201/files/k%202');
      expect(d.kind, LinkTargetKind.gatewayFile);
      expect(d.projectId, 'p 1');
      expect(d.storeKey, 'k 2');
    });

    test('other gateway paths are not files', () {
      expect(_classify('$_base/api/health').kind, LinkTargetKind.external);
      expect(_classify('/api/projects/p1/sessions').kind, LinkTargetKind.hostFile);
    });
  });

  group('classifyLink: files on the PC', () {
    test('file:// URIs become paths', () {
      final win = _classify('file:///C:/Users/me/note.md');
      expect(win.kind, LinkTargetKind.hostFile);
      expect(win.filePath, 'C:/Users/me/note.md');
      expect(win.baseDir, isNull);
      expect(win.fileName, 'note.md');
      expect(win.displayPath, 'C:/Users/me/note.md');

      final encoded = _classify('file:///C:/My%20Docs/plan.md#L10');
      expect(encoded.kind, LinkTargetKind.hostFile);
      expect(encoded.filePath, 'C:/My Docs/plan.md');

      final posix = _classify('file:///home/me/src/app.dart');
      expect(posix.kind, LinkTargetKind.hostFile);
      expect(posix.filePath, '/home/me/src/app.dart');
      expect(posix.fileName, 'app.dart');

      final unc = _classify('file://server/share/doc.txt');
      expect(unc.kind, LinkTargetKind.hostFile);
      expect(unc.filePath, r'\\server\share\doc.txt');

      final local = _classify('file://localhost/C:/x/y.txt');
      expect(local.kind, LinkTargetKind.hostFile);
      expect(local.filePath, 'C:/x/y.txt');
    });

    test('Windows drive and UNC paths are files, not schemes', () {
      final a = _classify(r'C:\work\readme.md');
      expect(a.kind, LinkTargetKind.hostFile);
      expect(a.filePath, r'C:\work\readme.md');
      expect(a.fileName, 'readme.md');

      final b = _classify('D:/work/a.tsx:12:4');
      expect(b.kind, LinkTargetKind.hostFile);
      expect(b.filePath, 'D:/work/a.tsx');
      expect(b.fileName, 'a.tsx');

      final c = _classify(r'\\nas\share\report.csv');
      expect(c.kind, LinkTargetKind.hostFile);
      expect(c.filePath, r'\\nas\share\report.csv');
      expect(c.fileName, 'report.csv');
    });

    test('POSIX absolute and home-relative paths stay anchored', () {
      final a = _classify('/var/log/app.log', cwd: '/home/me');
      expect(a.kind, LinkTargetKind.hostFile);
      expect(a.filePath, '/var/log/app.log');
      expect(a.baseDir, isNull);

      final b = _classify('~/notes/todo.md', cwd: '/home/me');
      expect(b.kind, LinkTargetKind.hostFile);
      expect(b.filePath, '~/notes/todo.md');
      expect(b.baseDir, isNull);
      expect(b.fileName, 'todo.md');
    });

    test('relative paths resolve against the chat working folder', () {
      final a = _classify('docs/guide.md', cwd: r'D:\MyProject');
      expect(a.kind, LinkTargetKind.hostFile);
      expect(a.filePath, 'docs/guide.md');
      expect(a.baseDir, r'D:\MyProject');
      expect(a.displayPath, r'D:\MyProject\docs\guide.md');

      final b = _classify('./src/main.dart:42', cwd: r'D:\MyProject');
      expect(b.filePath, './src/main.dart');
      expect(b.baseDir, r'D:\MyProject');

      final c = _classify('README.md#install', cwd: '/proj');
      expect(c.filePath, 'README.md');
      expect(c.baseDir, '/proj');
      expect(c.displayPath, '/proj/README.md');

      final d = _classify('my%20file.txt');
      expect(d.filePath, 'my file.txt');
      expect(d.baseDir, isNull);
    });

    test('links that are just a slash or dots are ignored', () {
      expect(_classify('?q=1').kind, LinkTargetKind.ignore);
    });
  });

  group('file tab l10n', () {
    test('new strings are translated in Russian and pattern placeholders work', () {
      for (final s in const [
        'Open external link?',
        'This link leads to an external site. It will open in your browser:',
        'Open in browser',
        'This link opens outside PocketHarness:',
        'Open',
        'Minimize',
        'No preview for this file type',
        'This file is empty',
        'File not found on the PC',
        'File preview needs a newer PocketHarness gateway on the PC',
        'This link does not point to a valid file',
        'Could not read the file',
        'This device cannot read files on the PC — the Host files permission is off',
      ]) {
        expect(L10n.lookup('ru', s), isNot(s), reason: s);
        for (final code in const ['de', 'fr', 'es', 'it', 'pt', 'pl', 'tr', 'vi', 'id', 'ja', 'ko', 'zh', 'uk']) {
          expect(L10n.lookup(code, s), isNot(s), reason: '$code: $s');
        }
      }
      expect(L10n.lookup('ru', 'Showing the first 128 KB of 2.4 MB'), 'Показаны первые 128 KB из 2.4 MB');
      expect(L10n.lookup('de', 'Showing the first 128 KB of 2.4 MB'), 'Die ersten 128 KB von 2.4 MB werden angezeigt');
    });
  });
}
