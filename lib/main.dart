import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'screens/connect_screen.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(PocketHarnessApp(prefs: prefs));
}

class PocketHarnessApp extends StatelessWidget {
  const PocketHarnessApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PocketHarness',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: _StartGate(prefs: prefs),
    );
  }
}

class _StartGate extends StatefulWidget {
  const _StartGate({required this.prefs});

  final SharedPreferences prefs;

  @override
  State<_StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<_StartGate> {
  Widget? _page;

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Future<void> _probe() async {
    final saved = ConnectionStore.load(widget.prefs);
    if (saved == null) {
      if (!mounted) return;
      setState(() => _page = ConnectScreen(prefs: widget.prefs));
      return;
    }
    final client = ApiClient(
      baseUrl: saved.baseUrl,
      token: saved.token,
      scopes: saved.scopes,
      isMaster: saved.isMaster,
    );
    try {
      final health = await client.health();
      try {
        client.applyAccess(await client.authMe());
      } catch (_) {
        // Older bridge without /api/auth/me: keep the saved/master scopes.
      }
      if (!mounted) {
        client.close();
        return;
      }
      setState(() => _page = HomeScreen(client: client, prefs: widget.prefs, hostname: health.hostname));
    } catch (e) {
      client.close();
      if (!mounted) return;
      final msg = e is ApiException && e.statusCode == 401
          ? 'This device lost access (revoked or expired). Request access again or enter a token.'
          : e.toString();
      setState(() => _page = ConnectScreen(
            prefs: widget.prefs,
            initialUrl: saved.baseUrl,
            initialToken: saved.isMaster ? saved.token : '',
            initialError: msg,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _page ?? const _SplashScreen();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: BColor.accent, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.auto_awesome_rounded, size: 26, color: Colors.white),
            ),
            const SizedBox(height: 16),
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
