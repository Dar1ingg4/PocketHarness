import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_settings.dart';
import 'platform_native.dart';
import 'theme.dart';
import 'widgets/brand_logo.dart';

/// Locks the whole app behind the phone's screen lock (fingerprint / face /
/// PIN) when Settings → App lock is on. Re-locks after the app has been in the
/// background for the configured number of minutes (0 = every time).
///
/// Uses Android's KeyguardManager through [NativePlatform.authenticate], so no
/// extra plugin is needed. When the phone has no screen lock at all, the gate
/// lets the user in (there is nothing to verify against).
class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.prefs, required this.child});

  final SharedPreferences prefs;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _locked = false;
  bool _authenticating = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (AppSettings.appLockEnabled(widget.prefs)) {
      _locked = true;
      unawaited(_unlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftAt ??= DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    final left = _leftAt;
    _leftAt = null;
    if (!AppSettings.appLockEnabled(widget.prefs) || _locked) return;
    if (left == null) return;
    final timeout = AppSettings.appLockTimeoutMinutes(widget.prefs);
    if (timeout <= 0 || DateTime.now().difference(left) >= Duration(minutes: timeout)) {
      setState(() => _locked = true);
      unawaited(_unlock());
    }
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    _authenticating = true;
    final ok = await NativePlatform.authenticate(
      title: 'Unlock PocketHarness',
      subtitle: 'Confirm your screen lock to open the app',
    );
    _authenticating = false;
    if (!mounted) return;
    if (ok) {
      setState(() => _locked = false);
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (!_locked) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Keep the app underneath so nothing is torn down while locked.
        Offstage(child: TickerMode(enabled: false, child: child)),
        AbsorbPointer(
          child: ColoredBox(
            color: BColor.bg,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BrandLogo(size: 72, radius: 18),
                      const SizedBox(height: 18),
                      Text(
                        'PocketHarness is locked',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: BColor.text),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Unlock with your fingerprint, face or screen PIN.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, height: 1.4, color: BColor.dim),
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        key: const ValueKey('app-unlock'),
                        style: FilledButton.styleFrom(minimumSize: const Size(180, 46)),
                        onPressed: _authenticating ? null : _unlock,
                        icon: _authenticating
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.lock_open_rounded, size: 18),
                        label: Text(_authenticating ? 'Waiting for screen lock…' : 'Unlock'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
