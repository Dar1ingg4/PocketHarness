import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/control_text.dart';
import 'package:pocket_harness/models.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/widgets/attachments_sheet.dart';

String _json(Object v) => jsonEncode(v);

void main() {
  group('storage scopes and models', () {
    test('userFiles and hostFiles are separate scopes', () {
      expect(kAllScopes, ['view', 'send', 'models', 'admin', 'userFiles', 'hostFiles', 'host']);
      final c = ApiClient(baseUrl: 'http://x:8787', token: 't', scopes: ['view', 'send', 'userFiles']);
      expect(c.can('userFiles'), isTrue);
      expect(c.can('hostFiles'), isFalse);
      expect(c.can('admin'), isFalse);
      // master token / full access may do everything
      final full = ApiClient(baseUrl: 'http://x:8787', token: 't', isMaster: true, scopes: const []);
      expect(full.can('hostFiles'), isTrue);
    });

    test('UploadedFile carries user-storage ids and host-storage paths', () {
      final user = UploadedFile.fromJson({
        'id': 'a' * 24,
        'name': 'note.txt',
        'size': 12,
        'mime': 'text/plain',
        'createdAt': 1700000000000,
      });
      expect(user.isHost, isFalse);
      expect(user.key, 'id:${'a' * 24}');
      expect(user.createdAt, 1700000000000);
      expect(user.toPromptJson(), {'id': 'a' * 24, 'name': 'note.txt'});

      final host = UploadedFile.host(
        path: r'C:\Users\me\Pictures\photo.png',
        name: 'photo.png',
        size: 100,
        mime: 'image/png',
      );
      expect(host.isHost, isTrue);
      expect(host.id, isEmpty);
      expect(host.key, r'host:C:\Users\me\Pictures\photo.png');
      expect(host.toPromptJson(), {'hostPath': r'C:\Users\me\Pictures\photo.png', 'name': 'photo.png'});
      // unnamed host files fall back to the path, unknown mimes to octet-stream
      final bare = UploadedFile.host(path: '/tmp/x', name: '', size: 1, mime: '');
      expect(bare.name, '/tmp/x');
      expect(bare.mime, 'application/octet-stream');
    });

    test('HostListing parses folders, files, roots and truncation', () {
      final l = HostListing.fromJson({
        'ok': true,
        'path': r'C:\Users\me',
        'parent': null,
        'roots': [
          {'name': 'me', 'path': r'C:\Users\me', 'kind': 'root'},
          {'name': r'C:\', 'path': r'C:\', 'kind': 'root'},
        ],
        'entries': [
          {'name': 'Pictures', 'path': r'C:\Users\me\Pictures', 'kind': 'dir'},
          {'name': 'readme.txt', 'path': r'C:\Users\me\readme.txt', 'kind': 'file', 'size': 42, 'mime': 'text/plain'},
          {'name': 'pic.png', 'path': r'C:\Users\me\pic.png', 'kind': 'file', 'size': 3, 'mime': 'image/png'},
        ],
        'truncated': true,
      });
      expect(l.ok, isTrue);
      expect(l.path, r'C:\Users\me');
      expect(l.parent, isNull);
      expect(l.truncated, isTrue);
      expect(l.roots, hasLength(2));
      expect(l.roots.first.isRoot, isTrue);
      expect(l.roots.first.isDir, isTrue);
      expect(l.entries, hasLength(3));
      expect(l.entries[0].isDir, isTrue);
      expect(l.entries[1].isDir, isFalse);
      expect(l.entries[1].size, 42);
      expect(l.entries[2].isImage, isTrue);
      expect(l.entries[2].isRoot, isFalse);
      // the server may report an error payload
      final bad = HostListing.fromJson({'ok': false, 'error': 'outside_roots', 'message': 'nope'});
      expect(bad.ok, isFalse);
      expect(bad.error, 'outside_roots');
      expect(bad.entries, isEmpty);
    });

    test('control errors explain host storage failures', () {
      expect(controlErrorText('host_file_not_found'), contains('no longer on the PC'));
      expect(controlErrorText('host_file_too_large'), contains('25 MB'));
      expect(controlErrorText('host_file_not_a_file'), contains('folder'));
      expect(controlErrorText('outside_roots'), contains('shared'));
      expect(controlErrorText('host_path_denied'), contains('denied'));
    });
  });

  group('ApiClient storage endpoints', () {
    test('resolveUrl turns bridge file paths into absolute URLs', () {
      final c = ApiClient(baseUrl: '100.122.34.95:8787', token: 't');
      expect(c.resolveUrl('/api/projects/p/files/k'), 'http://100.122.34.95:8787/api/projects/p/files/k');
      expect(c.resolveUrl('https://cdn.example/x.png'), 'https://cdn.example/x.png');
      expect(c.resolveUrl('http://host/y.png'), 'http://host/y.png');
      expect(c.resolveUrl('api/x'), 'http://100.122.34.95:8787/api/x');
      expect(c.resolveUrl('  '), '');
    });

    test('userFiles, removeUserFile and hostFiles talk to the gateway', () async {
      final seen = <String>[];
      final mock = MockClient((req) async {
        final q = req.url.hasQuery ? '?${req.url.query}' : '';
        seen.add('${req.method} ${req.url.path}$q');
        if (req.url.path == '/api/user-files' && req.method == 'GET') {
          return http.Response(
            _json({
              'ok': true,
              'files': [
                {'id': 'b' * 24, 'name': 'report.pdf', 'size': 2048, 'mime': 'application/pdf', 'createdAt': 1700000000000},
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/user-files/remove' && req.method == 'POST') {
          return http.Response('{"ok":true}', 200);
        }
        if (req.url.path == '/api/host-files' && req.method == 'GET') {
          final p = req.url.queryParameters['path'];
          if (p == null || p.isEmpty) {
            return http.Response(
              _json({
                'ok': true,
                'path': r'C:\Users\me',
                'parent': null,
                'roots': [
                  {'name': 'me', 'path': r'C:\Users\me', 'kind': 'root'},
                ],
                'entries': [
                  {'name': 'Pictures', 'path': r'C:\Users\me\Pictures', 'kind': 'dir'},
                  {'name': 'a.png', 'path': r'C:\Users\me\a.png', 'kind': 'file', 'size': 100, 'mime': 'image/png'},
                ],
                'truncated': false,
              }),
              200,
            );
          }
          return http.Response(
            _json({
              'ok': true,
              'path': p,
              'parent': r'C:\Users\me',
              'roots': [
                {'name': 'me', 'path': r'C:\Users\me', 'kind': 'root'},
              ],
              'entries': [
                {'name': 'photo.png', 'path': '$p\\photo.png', 'kind': 'file', 'size': 3, 'mime': 'image/png'},
              ],
              'truncated': false,
            }),
            200,
          );
        }
        return http.Response('{"error":{"code":"not_found","message":"Nothing here"}}', 404);
      });
      final c = ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', httpClient: mock);

      final files = await c.userFiles();
      expect(files, hasLength(1));
      expect(files.first.id, 'b' * 24);
      expect(files.first.name, 'report.pdf');
      expect(files.first.size, 2048);
      expect(files.first.createdAt, 1700000000000);
      expect(files.first.isHost, isFalse);

      await c.removeUserFile(files.first.id);
      // removing a file that is already gone is not an error
      await c.removeUserFile('c' * 24);

      final home = await c.hostFiles();
      expect(home.ok, isTrue);
      expect(home.path, r'C:\Users\me');
      expect(home.parent, isNull);
      expect(home.roots.single.isRoot, isTrue);
      expect(home.entries.map((e) => e.name), ['Pictures', 'a.png']);
      expect(home.entries.last.isImage, isTrue);

      final sub = await c.hostFiles(path: r'C:\Users\me\Pictures');
      expect(sub.entries.single.name, 'photo.png');
      expect(sub.parent, r'C:\Users\me');

      expect(seen, [
        'GET /api/user-files',
        'POST /api/user-files/remove',
        'POST /api/user-files/remove',
        'GET /api/host-files',
        'GET /api/host-files?path=C%3A%5CUsers%5Cme%5CPictures',
      ]);
    });

    test('permission errors from the gateway reach the caller', () async {
      final mock = MockClient((req) async => http.Response(
            _json({
              'error': {
                'code': 'insufficient_scope',
                'message': 'This device is not allowed to do that (needs the "hostFiles" permission)',
              },
            }),
            403,
          ));
      final c = ApiClient(baseUrl: 'http://x:8787', token: 'tok', httpClient: mock);
      await expectLater(
        c.hostFiles(),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.message, 'message', contains('hostFiles'))),
      );
    });
  });

  group('AttachmentsSheet', () {
    ApiClient buildClient({List<String> scopes = const ['view', 'send', 'userFiles', 'hostFiles']}) {
      final mock = MockClient((req) async {
        if (req.url.path == '/api/user-files' && req.method == 'GET') {
          return http.Response(
            _json({
              'ok': true,
              'files': [
                {'id': 'd' * 24, 'name': 'notes.txt', 'size': 1200, 'mime': 'text/plain', 'createdAt': 1700000000000},
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/user-files/remove' && req.method == 'POST') {
          return http.Response('{"ok":true}', 200);
        }
        if (req.url.path == '/api/host-files' && req.method == 'GET') {
          final p = req.url.queryParameters['path'];
          if (p == null || p.isEmpty || p == r'C:\Users\me') {
            return http.Response(
              _json({
                'ok': true,
                'path': r'C:\Users\me',
                'parent': null,
                'roots': [
                  {'name': 'me', 'path': r'C:\Users\me', 'kind': 'root'},
                ],
                'entries': [
                  {'name': 'Pictures', 'path': r'C:\Users\me\Pictures', 'kind': 'dir'},
                  {'name': 'readme.md', 'path': r'C:\Users\me\readme.md', 'kind': 'file', 'size': 10, 'mime': 'text/markdown'},
                ],
              }),
              200,
            );
          }
          return http.Response(
            _json({
              'ok': true,
              'path': p,
              'parent': r'C:\Users\me',
              'roots': [
                {'name': 'me', 'path': r'C:\Users\me', 'kind': 'root'},
              ],
              'entries': [
                {'name': 'photo.png', 'path': '$p\\photo.png', 'kind': 'file', 'size': 3, 'mime': 'image/png'},
              ],
            }),
            200,
          );
        }
        return http.Response('{"error":{"code":"not_found","message":"Nothing here"}}', 404);
      });
      return ApiClient(baseUrl: 'http://10.0.2.2:8787', token: 'tok', scopes: scopes, httpClient: mock);
    }

    Future<void> openSheet(
      WidgetTester tester,
      ApiClient client, {
      required List<UploadedFile> attached,
      List<UploadedFile>? detached,
      int maxAttachments = 8,
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: ctx,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => AttachmentsSheet(
                    client: client,
                    alreadyAttached: {for (final f in attached) f.key},
                    maxAttachments: maxAttachments,
                    onAttach: (f) {
                      if (attached.length >= maxAttachments) return false;
                      attached.add(f);
                      return true;
                    },
                    onDetach: (f) {
                      detached?.add(f);
                      attached.removeWhere((x) => x.key == f.key);
                    },
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('lists user storage files, attaches them and switches to host storage', (tester) async {
      final client = buildClient();
      final attached = <UploadedFile>[];
      await openSheet(tester, client, attached: attached);

      expect(find.byKey(const ValueKey('attach-sheet')), findsOneWidget);
      expect(find.text('User storage'), findsOneWidget);
      expect(find.text('Host storage'), findsOneWidget);
      expect(find.text('notes.txt'), findsOneWidget);
      expect(find.textContaining('1.2 KB'), findsOneWidget);

      // tap the row — it becomes a pending attachment and gets a check mark
      await tester.tap(find.byKey(ValueKey('attach-user-${'d' * 24}')));
      await tester.pump();
      expect(attached, hasLength(1));
      expect(attached.single.name, 'notes.txt');
      expect(attached.single.isHost, isFalse);
      expect(attached.single.id, 'd' * 24);
      expect(find.text('1 of 8'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      // tapping again does not duplicate
      await tester.tap(find.byKey(ValueKey('attach-user-${'d' * 24}')));
      await tester.pump();
      expect(attached, hasLength(1));

      // host storage: folders first, folder tap navigates, file tap attaches by path
      await tester.tap(find.byKey(const ValueKey('attach-tab-host')));
      await tester.pumpAndSettle();
      expect(find.text(r'C:\Users\me'), findsOneWidget);
      expect(find.text('Pictures'), findsOneWidget);
      expect(find.text('readme.md'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('attach-host-dir-Pictures')));
      await tester.pumpAndSettle();
      expect(find.text(r'C:\Users\me\Pictures'), findsOneWidget);
      expect(find.text('photo.png'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('attach-host-file-photo.png')));
      await tester.pump();
      expect(attached, hasLength(2));
      final host = attached.last;
      expect(host.isHost, isTrue);
      expect(host.hostPath, r'C:\Users\me\Pictures\photo.png');
      expect(host.toPromptJson(), {'hostPath': r'C:\Users\me\Pictures\photo.png', 'name': 'photo.png'});
      expect(find.text('2 of 8'), findsOneWidget);

      // up one folder goes back to the home listing
      await tester.tap(find.byKey(const ValueKey('attach-host-up')));
      await tester.pumpAndSettle();
      expect(find.text('readme.md'), findsOneWidget);
    });

    testWidgets('deleting a user-storage file detaches it and removes it from the list', (tester) async {
      final client = buildClient();
      final attached = <UploadedFile>[];
      final detached = <UploadedFile>[];
      await openSheet(tester, client, attached: attached, detached: detached);

      await tester.tap(find.byKey(ValueKey('attach-user-${'d' * 24}')));
      await tester.pump();
      expect(attached, hasLength(1));

      await tester.tap(find.byTooltip('Delete from storage'));
      await tester.pumpAndSettle();
      expect(find.text('notes.txt'), findsNothing);
      expect(find.text('User storage is empty'), findsOneWidget);
      expect(detached, hasLength(1));
      expect(detached.single.id, 'd' * 24);
    });

    testWidgets('respects the attachment limit', (tester) async {
      final client = buildClient();
      final attached = <UploadedFile>[];
      await openSheet(tester, client, attached: attached, maxAttachments: 1);

      await tester.tap(find.byKey(ValueKey('attach-user-${'d' * 24}')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('attach-tab-host')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('attach-host-file-readme.md')));
      await tester.pump();
      expect(attached, hasLength(1));
      expect(find.text('Up to 1 attachments per message'), findsOneWidget);
    });

    testWidgets('shows only the permitted storage and explains missing permissions', (tester) async {
      // only host files allowed: user tab is locked, host storage opens first
      final hostOnly = buildClient(scopes: const ['view', 'send', 'hostFiles']);
      final attached = <UploadedFile>[];
      await openSheet(tester, hostOnly, attached: attached);
      expect(find.text('Host storage'), findsOneWidget);
      expect(find.text('readme.md'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('attach-tab-user')));
      await tester.pumpAndSettle();
      // stays on host storage — the user tab is locked
      expect(find.text('readme.md'), findsOneWidget);

      // neither permission: an explanation instead of storages
      final none = buildClient(scopes: const ['view', 'send']);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await openSheet(tester, none, attached: <UploadedFile>[]);
      expect(find.text('Attachments are off for this device'), findsOneWidget);
      expect(find.textContaining('User files'), findsOneWidget);
      expect(find.textContaining('Host files'), findsOneWidget);
      expect(find.byKey(const ValueKey('attach-tab-user')), findsNothing);
    });
  });
}
