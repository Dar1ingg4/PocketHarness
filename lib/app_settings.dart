import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart' show normalizeBridgeAddress;

/// App-wide preferences that are not tied to a single host.
class AppSettings {
  static const kAutoReconnectAfterStopKey = 'auto_reconnect_after_stop_v1';

  /// When the PC stops remote control (■ Stop in the overlay) and keeps this
  /// device remembered (✕), should PocketHarness sign back in on its own once
  /// the PC releases the hold?
  ///
  /// Off by default: the app stops all traffic to the PC and stays
  /// disconnected until the user taps Reconnect.
  static bool autoReconnectAfterStop(SharedPreferences prefs) =>
      prefs.getBool(kAutoReconnectAfterStopKey) ?? false;

  static Future<void> setAutoReconnectAfterStop(SharedPreferences prefs, bool value) =>
      prefs.setBool(kAutoReconnectAfterStopKey, value);
}

/// Remembers that the PC stopped remote control for a host (■ Stop in the
/// overlay). While set, a cold start does not silently sign in: the connect
/// screen asks the user to confirm with Connect.
class StopHoldStore {
  static String _key(String baseUrl) => 'stopped_on_pc:${normalizeBridgeAddress(baseUrl).toLowerCase()}';

  static bool isHeld(SharedPreferences prefs, String baseUrl) => prefs.getBool(_key(baseUrl)) ?? false;

  static Future<void> mark(SharedPreferences prefs, String baseUrl) => prefs.setBool(_key(baseUrl), true);

  static Future<void> clear(SharedPreferences prefs, String baseUrl) => prefs.remove(_key(baseUrl));
}
