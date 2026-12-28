import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/api.dart';
import 'package:pocket_harness/app_role.dart';
import 'package:pocket_harness/host/host_native.dart';
import 'package:pocket_harness/host/host_service.dart';
import 'package:pocket_harness/l10n.dart';
import 'package:pocket_harness/main.dart';
import 'package:pocket_harness/screens/connect_screen.dart';
import 'package:pocket_harness/screens/host_screen.dart';
import 'package:pocket_harness/theme.dart';
import 'package:pocket_harness/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _base = 'http://10.0.2.2:8787';

class FakeHostNative implements HostNativeApi {
  FakeHostNative({
    HostStatus? status,
    this.allowScreen = true,
  }) : st = status ??
            const HostStatus(
              screen: false,
              accessibility: false,
              width: 1080,
              height: 2400,
              model: 'Pixel 9',
              android: '15',
            );

  HostStatus st;
  bool allowScreen;
  int requestScreenCalls = 0;
  int stopScreenCalls = 0;
  bool settingsOpened = false;
  int appInfoCalls = 0;
  bool appInfoResult = true;
  Future<Map<String, dynamic>> Function(String method, Map<String, dynamic> params)? onCommand;

  HostStatus _withPermissions({bool? screen, bool? accessibility}) => HostStatus(
        screen: screen ?? st.screen,
        accessibility: accessibility ?? st.accessibility,
        width: st.width,
        height: st.height,
        model: st.model,
        android: st.android,
        shell: st.shell,
        openApp: st.openApp,
      );

  @override
  Future<HostStatus> status() async => st;

  @override
  Future<bool> requestScreen() async {
    requestScreenCalls++;
    if (allowScreen) st = _withPermissions(screen: true);
    return allowScreen;
  }

  @override
  Future<bool> stopScreen() async {
    stopScreenCalls++;
    st = _withPermissions(screen: false);
    return true;
  }

  @override
  Future<bool> openAccessibilitySettings() async {
    settingsOpened = true;
    return true;
  }

  @override
  Future<bool> openAppInfoSettings() async {
    appInfoCalls++;
    return appInfoResult;
  }

  @override
  Future<Map<String, dynamic>> command(String method, Map<String, dynamic> params) async {
    final handler = onCommand;
    if (handler != null) return handler(method, params);
    return <String, dynamic>{'ok': true};
  }
}

class FakeHostSocket implements HostSocket {
  final StreamController<dynamic> _in = StreamController<dynamic>();
  final List<String> sent = [];
  bool closed = false;
  int? _closeCode;

  @override
  Stream<dynamic> get stream => _in.stream;

  @override
  int? get closeCode => _closeCode;

  @override
  void send(String data) => sent.add(data);

  @override
  Future<void> close([int? code, String? reason]) async {
    closed = true;
    // Do not wait for the controller's done future: a subscription that was
    // just cancelled may never complete it in a fake stream.
    if (!_in.isClosed) unawaited(_in.close());
  }

  void fromServer(Map<String, dynamic> msg) => _in.add(jsonEncode(msg));

  Future<void> drop() => _in.close();

  /// The gateway closes the socket with a WebSocket close code.
  Future<void> serverClose(int code, [String reason = '']) {
    _closeCode = code;
    return _in.close();
  }

  List<Map<String, dynamic>> get sentJson => sent.map((s) => Map<String, dynamic>.from(jsonDecode(s) as Map)).toList();
}

Future<void> _settle([int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 12));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ThemeController.instance.resetForTests();
  });

  group('RoleScreen and role routing', () {
    testWidgets('first launch without a role shows the role screen; choosing user opens Connect', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('role-screen')), findsOneWidget);
      expect(find.text('How do you want to use PocketHarness?'), findsOneWidget);
      expect(find.text('Control my PC'), findsOneWidget);
      expect(find.text('Use this phone from my PC'), findsOneWidget);
      // Connect screen is not shown before a role is chosen.
      expect(find.text('Connect'), findsNothing);

      await tester.tap(find.byKey(const Key('role-user')));
      await tester.pumpAndSettle();

      expect(prefs.getString('app_role_v1'), 'user');
      expect(find.byKey(const Key('connect-host-banner')), findsNothing);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Quick connect'), findsOneWidget);
    });

    testWidgets('choosing host saves the role and shows the host-mode banner on Connect', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(PocketHarnessApp(prefs: prefs));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('role-host')));
      await tester.pumpAndSettle();

      expect(prefs.getString('app_role_v1'), 'host');
      expect(AppRoleController.role.value, AppRole.host);
      expect(find.byKey(const Key('connect-host-banner')), findsOneWidget);
      expect(find.text('Phone host mode'), findsOneWidget);
      expect(find.text('This phone will be controlled by the PC agent after you connect.'), findsOneWidget);
    });

    testWidgets('Connect drawer has Change role which opens RoleScreen', (tester) async {
      SharedPreferences.setMockInitialValues({'app_role_v1': 'host'});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(MaterialApp(home: ConnectScreen(prefs: prefs, role: AppRole.host)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('connect-change-role')), findsOneWidget);

      await tester.tap(find.byKey(const Key('connect-change-role')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('role-screen')), findsOneWidget);
      expect(find.text('How do you want to use PocketHarness?'), findsOneWidget);
    });
  });

  group('HostService', () {
    late SharedPreferences prefs;
    late ApiClient client;
    late FakeHostNative native;
    late FakeHostSocket socket;
    late int connects;

    HostService makeService({
      HostAuthResult? auth,
      HostAuthResult Function()? authFn,
      Duration Function(int attempt)? retryDelay,
      FakeHostSocket? presetSocket,
    }) {
      connects = 0;
      return HostService(
        client: client,
        prefs: prefs,
        native: native,
        connector: (uri, headers) async {
          connects++;
          expect(uri.scheme, 'ws');
          expect(uri.host, '10.0.2.2');
          expect(uri.port, 8787);
          expect(uri.path, '/api/host/ws');
          expect(headers['Authorization'], 'Bearer phd_test');
          return presetSocket ?? socket;
        },
        authProbe: () async => authFn != null ? authFn() : (auth ?? const HostAuthResult(hasHostScope: true)),
        retryDelay: retryDelay ?? (_) => const Duration(milliseconds: 10),
      );
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({'device_name': 'Test Pixel', 'app_role_v1': 'host'});
      prefs = await SharedPreferences.getInstance();
      client = ApiClient(baseUrl: _base, token: 'phd_test', scopes: ['host']);
      native = FakeHostNative();
      socket = FakeHostSocket();
    });

    tearDown(() {
      client.close();
    });

    test('connects, sends hello and executes commands', () async {
      final service = makeService();
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);
      expect(connects, 1);

      final hello = socket.sentJson.firstWhere((m) => m['type'] == 'hello');
      expect(hello['device']['name'], 'Test Pixel');
      expect(hello['device']['model'], 'Pixel 9');
      expect(hello['device']['android'], '15');
      expect(hello['capabilities'], containsAll(['screenshot', 'ui', 'input', 'shell', 'open_app']));
      expect(hello['permissions'], {'screen': false, 'accessibility': false, 'shell': true});

      // status command is answered from the native status.
      socket.fromServer({'id': 'h1', 'method': 'status', 'params': {}});
      await _settle(2);
      var reply = socket.sentJson.firstWhere((m) => m['id'] == 'h1');
      expect(reply['ok'], true);
      expect(reply['result']['screen'], false);
      expect(reply['result']['width'], 1080);

      // screenshot: Uint8List image becomes base64 in the JSON response.
      native.onCommand = (method, params) async {
        expect(method, 'screenshot');
        expect(params['quality'], 60);
        return {
          'image': Uint8List.fromList([1, 2, 3, 255]),
          'mime': 'image/jpeg',
          'width': 1080,
          'height': 2400,
        };
      };
      socket.fromServer({'id': 'h2', 'method': 'screenshot', 'params': {'quality': 60}});
      await _settle(2);
      reply = socket.sentJson.firstWhere((m) => m['id'] == 'h2');
      expect(reply['ok'], true);
      expect(reply['result']['image'], base64Encode([1, 2, 3, 255]));
      expect(reply['result']['mime'], 'image/jpeg');
      expect(reply['result']['width'], 1080);
      expect(service.log.first.method, 'screenshot');
      expect(service.log.first.ok, true);

      // Native error is forwarded with its code.
      native.onCommand = (method, params) async {
        throw HostNativeException('accessibility_not_enabled', 'Accessibility is turned off');
      };
      socket.fromServer({'id': 'h3', 'method': 'tap', 'params': {'x': 10, 'y': 20}});
      await _settle(2);
      reply = socket.sentJson.firstWhere((m) => m['id'] == 'h3');
      expect(reply['ok'], false);
      expect(reply['error']['code'], 'accessibility_not_enabled');
      expect(reply['error']['message'], 'Accessibility is turned off');
      expect(service.log.first.method, 'tap');
      expect(service.log.first.ok, false);

      // App-level ping gets a pong.
      socket.fromServer({'type': 'ping', 't': 42});
      await _settle(2);
      expect(socket.sentJson.any((m) => m['type'] == 'pong' && m['t'] == 42), isTrue);

      await service.stop();
      expect(service.state, HostConnState.idle);
      expect(socket.closed, isTrue);
      service.dispose();
    });

    test('missing host scope stops with forbidden and never opens a socket', () async {
      final service = makeService(auth: const HostAuthResult(hasHostScope: false));
      await service.start();
      await _settle();
      expect(service.state, HostConnState.forbidden);
      expect(connects, 0);
      service.dispose();
    });

    test('PC stopped the device: unauthorized -> stoppedByPc, no reconnect loop', () async {
      var allowed = false;
      final service = makeService(authFn: () => HostAuthResult(hasHostScope: allowed, unauthorized: !allowed, message: 'Access denied'));
      await service.start();
      await _settle();
      expect(service.state, HostConnState.stoppedByPc);
      expect(connects, 0);
      // No background retry timer is armed in the stopped state.
      await _settle(6);
      expect(service.state, HostConnState.stoppedByPc);
      expect(connects, 0);

      allowed = true;
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);
      expect(connects, 1);
      await service.stop();
      service.dispose();
    });

    test('connection loss reconnects with a fresh socket', () async {
      final first = FakeHostSocket();
      var n = 0;
      final service = HostService(
        client: client,
        prefs: prefs,
        native: native,
        connector: (uri, headers) async {
          n++;
          return n == 1 ? first : socket;
        },
        authProbe: () async => const HostAuthResult(hasHostScope: true),
        retryDelay: (_) => const Duration(milliseconds: 120),
      );
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);
      expect(n, 1);

      await first.drop();
      await _settle(2);
      expect(service.state, HostConnState.reconnecting);
      await _settle(12);
      expect(service.state, HostConnState.connected);
      expect(n, 2);
      await service.stop();
      service.dispose();
    });

    test('gateway close 4001 (disconnected on the PC) stops instead of reconnecting', () async {
      final first = FakeHostSocket();
      final second = FakeHostSocket();
      var n = 0;
      final service = HostService(
        client: client,
        prefs: prefs,
        native: native,
        connector: (uri, headers) async => (++n) == 1 ? first : second,
        authProbe: () async => const HostAuthResult(hasHostScope: true),
        retryDelay: (_) => const Duration(milliseconds: 10),
      );
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);
      expect(n, 1);

      await first.serverClose(HostService.closeDisconnectedOnPc, 'Disconnected on the PC');
      await _settle(2);
      expect(service.state, HostConnState.stoppedByPc);
      // No background reconnect even after several retry delays.
      await _settle(12);
      expect(service.state, HostConnState.stoppedByPc);
      expect(n, 1);

      // Tapping Reconnect (start) opens a fresh socket and says hello again.
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);
      expect(n, 2);
      expect(second.sentJson.any((m) => m['type'] == 'hello'), isTrue);
      await service.stop();
      service.dispose();
    });

    test('gateway close 4000 (replaced by newer connection) stops instead of kicking it', () async {
      final service = makeService();
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);

      await socket.serverClose(HostService.closeReplacedByNewer, 'Replaced by a newer host connection');
      await _settle(12);
      expect(service.state, HostConnState.stoppedByPc);
      expect(service.message, contains('newer'));
      expect(connects, 1);
      service.dispose();
    });

    test('stopping hosting also ends screen sharing (cast notification does not outlive it)', () async {
      native.st = const HostStatus(screen: true, accessibility: false, width: 1080, height: 2400, model: 'Pixel 9', android: '15');
      final service = makeService();
      await service.start();
      await _settle();
      expect(service.state, HostConnState.connected);
      expect(service.permissions?.screen, isTrue);

      await service.stop();
      await _settle(4);
      expect(service.state, HostConnState.idle);
      expect(native.stopScreenCalls, 1);
      expect(service.permissions?.screen, isFalse);
      service.dispose();
    });

    test('the PC stopping hosting ends screen sharing too', () async {
      native.st = const HostStatus(screen: true, accessibility: false, width: 1080, height: 2400, model: 'Pixel 9', android: '15');
      final service = makeService();
      await service.start();
      await _settle();
      await socket.serverClose(HostService.closeDisconnectedOnPc, 'Stopped on the PC');
      await _settle(12);
      expect(service.state, HostConnState.stoppedByPc);
      expect(native.stopScreenCalls, 1);
      expect(service.permissions?.screen, isFalse);
      service.dispose();
    });

    test('permission changes are announced with a fresh hello', () async {
      final service = makeService();
      await service.start();
      await _settle();
      expect(socket.sentJson.where((m) => m['type'] == 'hello').length, 1);

      native.st = const HostStatus(screen: true, accessibility: true, width: 1080, height: 2400, model: 'Pixel 9', android: '15');
      await service.refreshPermissions();
      await _settle(2);
      final hellos = socket.sentJson.where((m) => m['type'] == 'hello').toList();
      expect(hellos.length, 2);
      expect(hellos.last['permissions'], {'screen': true, 'accessibility': true, 'shell': true});

      // Unchanged permissions do not spam the PC.
      await service.refreshPermissions();
      await _settle(2);
      expect(socket.sentJson.where((m) => m['type'] == 'hello').length, 2);
      await service.stop();
      service.dispose();
    });
  });

  group('HostScreen UI', () {
    Future<({HostService service, FakeHostNative native, FakeHostSocket socket, ApiClient client})> open(
      WidgetTester tester, {
      HostAuthResult? auth,
      bool onboarding = false,
      bool seenBefore = false,
      bool appTheme = false,
    }) async {
      SharedPreferences.setMockInitialValues({
        'device_name': 'Test Pixel',
        'app_role_v1': 'host',
        if (seenBefore) 'host_onboarding_seen_v1': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final client = ApiClient(baseUrl: _base, token: 'phd_test', scopes: ['host']);
      final native = FakeHostNative();
      final socket = FakeHostSocket();
      final service = HostService(
        client: client,
        prefs: prefs,
        native: native,
        connector: (uri, headers) async => socket,
        authProbe: () async => auth ?? const HostAuthResult(hasHostScope: true),
        retryDelay: (_) => const Duration(milliseconds: 20),
      );
      addTearDown(() {
        service.dispose();
        client.close();
      });
      final screen = HostScreen(
        client: client,
        prefs: prefs,
        hostname: 'TestPC',
        service: service,
        showOnboarding: onboarding,
      );
      // The real app wraps screens in the custom button theme
      // (minimumSize: Size.fromHeight -> infinite preferred width). Buttons
      // placed inside a Row must override that, otherwise the whole body fails
      // to lay out with "BoxConstraints forces an infinite width".
      await tester.pumpWidget(appTheme
          ? ListenableBuilder(
              listenable: L10n.language,
              builder: (context, _) => MaterialApp(
                theme: buildAppTheme(),
                builder: (context, child) => L10nScope(
                  notifier: L10n.language,
                  child: child ?? const SizedBox.shrink(),
                ),
                home: screen,
              ),
            )
          : MaterialApp(home: screen));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      return (service: service, native: native, socket: socket, client: client);
    }

    testWidgets('shows connected state, permissions and allows screen capture', (tester) async {
      final ctx = await open(tester);
      await tester.pump(const Duration(milliseconds: 30));

      expect(find.byKey(const Key('host-screen')), findsOneWidget);
      expect(find.text('Hosting is active'), findsOneWidget);
      expect(find.text('Phone host'), findsOneWidget);
      expect(find.text('Pixel 9 · Android 15'), findsOneWidget);
      expect(find.text('Screen capture'), findsOneWidget);
      expect(find.text('Accessibility'), findsOneWidget);
      expect(find.text('Shell commands'), findsOneWidget);
      expect(find.text('No commands yet. Ask the agent on your PC to use the phone tools.'), findsOneWidget);
      expect(find.byKey(const Key('host-stop')), findsOneWidget);

      // Screen permission: Allow -> Android consent granted -> chip flips to On,
      // the button becomes Stop and the new state is announced to the PC.
      expect(ctx.native.requestScreenCalls, 0);
      await tester.tap(find.byKey(const Key('host-allow-screen')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(ctx.native.requestScreenCalls, 1);
      expect(find.text('On'), findsNWidgets(2)); // screen + shell
      expect(find.byKey(const Key('host-allow-screen')), findsNothing);
      expect(ctx.socket.sentJson.where((m) => m['type'] == 'hello').last['permissions']['screen'], true);
      expect(find.text('Stop'), findsOneWidget);

      // Tapping Stop ends screen sharing.
      await tester.tap(find.text('Stop'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(ctx.native.stopScreenCalls, 1);
      expect(find.byKey(const Key('host-allow-screen')), findsOneWidget);
      expect(find.text('Off'), findsNWidgets(2)); // screen + accessibility
    });

    testWidgets('first run shows the permissions explanation dialog once', (tester) async {
      final ctx = await open(tester, onboarding: true);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const Key('host-onboarding')), findsOneWidget);
      expect(find.text('Before you start hosting'), findsOneWidget);
      expect(find.text('Screen'), findsOneWidget);
      expect(find.text('Accessibility'), findsWidgets);
      expect(find.text('Shell inside the app'), findsOneWidget);
      expect(find.textContaining('Nothing is shared until you start hosting.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('host-onboarding-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('host-onboarding')), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(AppRoleController.hostOnboardingSeen(prefs), isTrue);
      // Hosting stayed active behind the dialog.
      expect(ctx.service.state, HostConnState.connected);
      expect(find.text('Hosting is active'), findsOneWidget);
    });

    testWidgets('stopped on the PC shows Reconnect', (tester) async {
      final ctx = await open(
        tester,
        auth: const HostAuthResult(hasHostScope: false, unauthorized: true, message: 'Access denied'),
      );
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.text('Stopped on the PC'), findsOneWidget);
      expect(find.byKey(const Key('host-reconnect')), findsOneWidget);
      expect(find.byKey(const Key('host-start')), findsOneWidget);

      // Tapping Reconnect re-runs the probe (still unauthorized in this fake).
      await tester.tap(find.byKey(const Key('host-reconnect')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.text('Stopped on the PC'), findsOneWidget);
      expect(ctx.service.state, HostConnState.stoppedByPc);
    });

    testWidgets('missing host scope explains what to tick on the PC', (tester) async {
      await open(tester, auth: const HostAuthResult(hasHostScope: false));
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.text('Host permission is missing'), findsOneWidget);
      expect(find.byKey(const Key('host-check-again')), findsOneWidget);
      expect(find.textContaining('tick “Host mode”'), findsOneWidget);
    });

    testWidgets('restricted settings hint is shown until Accessibility is on and opens App info', (tester) async {
      final ctx = await open(tester, appTheme: true);
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('host-restricted-hint')), findsOneWidget);
      expect(find.textContaining('Allow restricted settings'), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('host-open-app-info'))).width, lessThan(140));

      await tester.tap(find.byKey(const Key('host-open-app-info')));
      await tester.pump();
      expect(ctx.native.appInfoCalls, 1);

      // A failure to open Android settings is reported in a snackbar.
      ctx.native.appInfoResult = false;
      await tester.tap(find.byKey(const Key('host-open-app-info')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(ctx.native.appInfoCalls, 2);
      expect(find.text('Could not open Android settings.'), findsOneWidget);
      ctx.native.appInfoResult = true;

      // Once Android reports Accessibility as enabled the hint disappears.
      ctx.native.st = const HostStatus(screen: false, accessibility: true, width: 1080, height: 2400, model: 'Pixel 9', android: '15');
      await ctx.service.refreshPermissions();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('host-restricted-hint')), findsNothing);
      expect(find.text('On'), findsNWidgets(2));
    });

    testWidgets('recent commands from the PC are listed', (tester) async {
      final ctx = await open(tester);
      await tester.pump(const Duration(milliseconds: 30));
      ctx.native.onCommand = (method, params) async => {'ok': true};
      ctx.socket.fromServer({'id': 'a1', 'method': 'tap', 'params': {'x': 1, 'y': 2}});
      ctx.socket.fromServer({'id': 'a2', 'method': 'screenshot', 'params': {}});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('tap'), findsOneWidget);
      expect(find.text('screenshot'), findsOneWidget);
      expect(find.text('No commands yet. Ask the agent on your PC to use the phone tools.'), findsNothing);
    });

    testWidgets('lays out with the app button theme: forbidden state', (tester) async {
      await open(tester, auth: const HostAuthResult(hasHostScope: false), appTheme: true);
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      expect(find.text('Host permission is missing'), findsOneWidget);
      final check = find.byKey(const Key('host-check-again'));
      expect(check, findsOneWidget);
      // Compact button next to text, not an infinite-width bar.
      expect(tester.getSize(check).width, lessThan(200));
      expect(tester.getSize(find.byKey(const Key('host-open-accessibility'))).width, lessThan(220));
    });

    testWidgets('lays out with the app button theme: connected, allow screen and stop on PC', (tester) async {
      final ctx = await open(tester, appTheme: true);
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      expect(find.text('Hosting is active'), findsOneWidget);
      final allow = find.byKey(const Key('host-allow-screen'));
      expect(allow, findsOneWidget);
      expect(tester.getSize(allow).width, lessThan(160));
      final start = find.byKey(const Key('host-stop'));
      expect(tester.getSize(start).width, greaterThan(200));

      // Granting screen capture swaps Allow for the compact Stop button.
      await tester.tap(allow);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      final stop = find.byKey(const Key('host-stop-screen'));
      expect(stop, findsOneWidget);
      expect(tester.getSize(stop).width, lessThan(160));
      expect(ctx.service.permissions?.screen, isTrue);
    });

    testWidgets('lays out with the app button theme: stopped on PC and poll failures', (tester) async {
      await open(
        tester,
        auth: const HostAuthResult(hasHostScope: false, unauthorized: true, message: 'Access denied'),
        appTheme: true,
      );
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      expect(find.text('Stopped on the PC'), findsOneWidget);
      expect(tester.getSize(find.byKey(const Key('host-reconnect'))).width, lessThan(200));
    });

    testWidgets('Change role stops hosting and opens RoleScreen', (tester) async {
      final ctx = await open(tester);
      await tester.pump(const Duration(milliseconds: 30));
      expect(ctx.service.state, HostConnState.connected);

      await tester.tap(find.byKey(const Key('host-change-role')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('role-screen')), findsOneWidget);
      expect(ctx.service.state, HostConnState.idle);
    });
  });
}
