import 'package:shared_preferences/shared_preferences.dart';

/// Saved PC-side settings of the desktop control room (gateway location,
/// port, harness and extra arguments). Appearance lives in ThemeController
/// and L10n, shared with the phone app.
class DesktopSettings {
  DesktopSettings._();

  static const String kRepoKey = 'desktop_repo_v1';
  static const String kPortKey = 'desktop_port_v1';
  static const String kHarnessKey = 'desktop_harness_v1';
  static const String kExtraArgsKey = 'desktop_extra_args_v1';
  static const String kCdpPortKey = 'desktop_cdp_port_v1';

  static String repoDir(SharedPreferences p) => p.getString(kRepoKey) ?? '';
  static int port(SharedPreferences p) {
    final v = p.getInt(kPortKey) ?? 8787;
    return v >= 1 && v <= 65535 ? v : 8787;
  }

  static String harness(SharedPreferences p) => p.getString(kHarnessKey) ?? 'bionic';

  static String extraArgs(SharedPreferences p) => p.getString(kExtraArgsKey) ?? '';

  static int cdpPort(SharedPreferences p) {
    final v = p.getInt(kCdpPortKey) ?? 9222;
    return v >= 1 && v <= 65535 ? v : 9222;
  }

  static Future<void> save(
    SharedPreferences p, {
    String? repoDir,
    int? port,
    String? harness,
    String? extraArgs,
    int? cdpPort,
  }) async {
    if (repoDir != null) await p.setString(kRepoKey, repoDir);
    if (port != null) await p.setInt(kPortKey, port);
    if (harness != null) await p.setString(kHarnessKey, harness);
    if (extraArgs != null) await p.setString(kExtraArgsKey, extraArgs);
    if (cdpPort != null) await p.setInt(kCdpPortKey, cdpPort);
  }
}
