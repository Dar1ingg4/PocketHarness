import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What this phone is for: controlling a PC (the classic PocketHarness) or
/// acting as a host that the PC agent can see and control.
enum AppRole { user, host }

/// Persists the chosen role and the "host permissions" onboarding flag.
class AppRoleController {
  AppRoleController._();

  static const kRoleKey = 'app_role_v1';
  static const kHostOnboardingSeenKey = 'host_onboarding_seen_v1';

  /// Current role; `null` means the role has not been chosen yet (RoleScreen).
  static final ValueNotifier<AppRole?> role = ValueNotifier<AppRole?>(null);

  static AppRole? parse(String? raw) {
    if (raw == 'host') return AppRole.host;
    if (raw == 'user') return AppRole.user;
    return null;
  }

  static AppRole? load(SharedPreferences prefs) {
    final r = parse(prefs.getString(kRoleKey));
    role.value = r;
    return r;
  }

  static Future<void> setRole(SharedPreferences prefs, AppRole? value) async {
    if (value == null) {
      await prefs.remove(kRoleKey);
    } else {
      await prefs.setString(kRoleKey, value == AppRole.host ? 'host' : 'user');
    }
    role.value = value;
  }

  /// True after the user has seen the explanation of the host permissions.
  static bool hostOnboardingSeen(SharedPreferences prefs) =>
      prefs.getBool(kHostOnboardingSeenKey) ?? false;

  static Future<void> markHostOnboardingSeen(SharedPreferences prefs) =>
      prefs.setBool(kHostOnboardingSeenKey, true);
}
