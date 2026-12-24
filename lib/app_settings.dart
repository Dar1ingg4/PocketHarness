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

  // ---- Updates -------------------------------------------------------------

  static const kUpdateCheckOnStartupKey = 'update_check_on_startup_v1';

  /// Automatic update checks: GitHub Releases is asked when the app starts,
  /// every 4 hours while it runs and when a menu with the update row opens,
  /// so a new version is highlighted right away. On by default; when off the
  /// app never checks automatically and only the manual "Check for updates"
  /// button asks the release feed.
  static bool updateCheckOnStartup(SharedPreferences prefs) =>
      prefs.getBool(kUpdateCheckOnStartupKey) ?? true;

  static Future<void> setUpdateCheckOnStartup(SharedPreferences prefs, bool value) =>
      prefs.setBool(kUpdateCheckOnStartupKey, value);

  // ---- Notifications (agent alerts) ---------------------------------------

  static const kNotificationsEnabledKey = 'notifications_enabled_v1';
  static const kNotifyWorkingKey = 'notify_working_v1';
  static const kNotifyApprovalKey = 'notify_approval_v1';
  static const kNotifyFinishedKey = 'notify_finished_v1';
  static const kNotifyOnlyBackgroundKey = 'notify_only_background_v1';
  static const kBackgroundConnectionKey = 'background_connection_v1';
  static const kNotificationsAskedKey = 'notifications_permission_asked_v1';

  /// Master switch for agent notifications. On by default; Android still asks
  /// for the POST_NOTIFICATIONS permission once after the first sign-in.
  static bool notificationsEnabled(SharedPreferences prefs) =>
      prefs.getBool(kNotificationsEnabledKey) ?? true;

  static Future<void> setNotificationsEnabled(SharedPreferences prefs, bool value) =>
      prefs.setBool(kNotificationsEnabledKey, value);

  /// "Agent is working" alert (with a Stop button).
  static bool notifyWorking(SharedPreferences prefs) => prefs.getBool(kNotifyWorkingKey) ?? true;

  static Future<void> setNotifyWorking(SharedPreferences prefs, bool value) =>
      prefs.setBool(kNotifyWorkingKey, value);

  /// "Approval needed" alert (with the approval choices as buttons).
  static bool notifyApproval(SharedPreferences prefs) => prefs.getBool(kNotifyApprovalKey) ?? true;

  static Future<void> setNotifyApproval(SharedPreferences prefs, bool value) =>
      prefs.setBool(kNotifyApprovalKey, value);

  /// "Agent finished / stopped / error" alert.
  static bool notifyFinished(SharedPreferences prefs) => prefs.getBool(kNotifyFinishedKey) ?? true;

  static Future<void> setNotifyFinished(SharedPreferences prefs, bool value) =>
      prefs.setBool(kNotifyFinishedKey, value);

  /// Alert only while the app is not on screen (default).
  static bool notifyOnlyInBackground(SharedPreferences prefs) =>
      prefs.getBool(kNotifyOnlyBackgroundKey) ?? true;

  static Future<void> setNotifyOnlyInBackground(SharedPreferences prefs, bool value) =>
      prefs.setBool(kNotifyOnlyBackgroundKey, value);

  /// Foreground service with the ongoing "Connected to PC" notification that
  /// keeps the SSE stream alive while the app is in the background.
  static bool backgroundConnection(SharedPreferences prefs) =>
      prefs.getBool(kBackgroundConnectionKey) ?? true;

  static Future<void> setBackgroundConnection(SharedPreferences prefs, bool value) =>
      prefs.setBool(kBackgroundConnectionKey, value);

  /// Whether the one-time POST_NOTIFICATIONS prompt has already been shown.
  static bool notificationsAsked(SharedPreferences prefs) =>
      prefs.getBool(kNotificationsAskedKey) ?? false;

  static Future<void> setNotificationsAsked(SharedPreferences prefs, bool value) =>
      prefs.setBool(kNotificationsAskedKey, value);

  // ---- Security: app lock + lock-screen privacy ---------------------------

  static const kAppLockEnabledKey = 'app_lock_enabled_v1';
  static const kAppLockTimeoutKey = 'app_lock_timeout_min_v1';
  static const kHideNotificationTextKey = 'hide_notification_text_v1';

  /// Lock the app with the phone's screen lock (fingerprint / face / PIN).
  static bool appLockEnabled(SharedPreferences prefs) => prefs.getBool(kAppLockEnabledKey) ?? false;

  static Future<void> setAppLockEnabled(SharedPreferences prefs, bool value) =>
      prefs.setBool(kAppLockEnabledKey, value);

  /// Minutes of inactivity before the app asks to unlock again (0 = every time
  /// the app goes to the background).
  static int appLockTimeoutMinutes(SharedPreferences prefs) => prefs.getInt(kAppLockTimeoutKey) ?? 5;

  static Future<void> setAppLockTimeoutMinutes(SharedPreferences prefs, int value) =>
      prefs.setInt(kAppLockTimeoutKey, value.clamp(0, 240));

  /// Hide notification text on the lock screen (Android VISIBILITY_SECRET).
  static bool hideNotificationText(SharedPreferences prefs) =>
      prefs.getBool(kHideNotificationTextKey) ?? false;

  static Future<void> setHideNotificationText(SharedPreferences prefs, bool value) =>
      prefs.setBool(kHideNotificationTextKey, value);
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
