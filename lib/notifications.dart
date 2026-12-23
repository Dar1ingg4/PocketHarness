import 'dart:async';

import 'package:flutter/services.dart';

/// One action button of a local notification (Approve / Deny / Stop).
class PhNotificationAction {
  const PhNotificationAction({required this.id, required this.label, this.payload = const {}, this.reply = false});

  final String id;
  final String label;

  /// Extra keys merged into the action payload that comes back to Dart.
  final Map<String, String> payload;

  /// Adds an inline text field (RemoteInput) to the action; the typed text
  /// comes back to Dart as `replyText`.
  final bool reply;
}

/// Thin wrapper over the Android channel `dev.pocketharness.app/notifications`.
///
/// Every method degrades gracefully (false / no-op) on other platforms or when
/// the channel is missing (widget tests), so callers never have to guard.
class PhNotifications {
  PhNotifications([MethodChannel? channel])
      : _ch = channel ?? const MethodChannel('dev.pocketharness.app/notifications');

  static PhNotifications instance = PhNotifications();

  final MethodChannel _ch;

  /// Installs the handler for actions that arrive while Dart is running
  /// (notification buttons pressed in the shade). Pass null to detach.
  void setActionHandler(void Function(Map<String, dynamic> action)? handler) {
    if (handler == null) {
      _ch.setMethodCallHandler(null);
      return;
    }
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onNotificationAction') {
        final raw = call.arguments;
        if (raw is Map) {
          final m = <String, dynamic>{};
          raw.forEach((k, v) {
            m['$k'] = v;
          });
          handler(m);
        }
      }
      return null;
    });
    unawaited(_invoke<dynamic>('setActionHandler'));
  }

  Future<bool> hasPermission() async => (await _invoke<bool>('permission')) ?? false;

  /// Shows the Android 13+ POST_NOTIFICATIONS dialog when needed; true if granted.
  Future<bool> requestPermission() async => (await _invoke<bool>('requestPermission')) ?? false;

  /// Opens the system notification settings of PocketHarness.
  Future<bool> openSettings() async => (await _invoke<bool>('openSettings')) ?? false;

  Future<bool> show({
    required int id,
    required String title,
    String body = '',
    String? bigText,
    List<PhNotificationAction> actions = const [],
    Map<String, String> payload = const {},
    bool ongoing = false,
    bool autoCancel = true,
    bool silentUpdate = false,
  }) async {
    final res = await _invoke<bool>('show', {
      'id': id,
      'title': title,
      'body': body,
      'bigText': bigText,
      'actions': [
        for (final a in actions)
          {'id': a.id, 'label': a.label, 'payload': a.payload, if (a.reply) 'reply': true},
      ],
      'payload': payload,
      'ongoing': ongoing,
      'autoCancel': autoCancel,
      'silentUpdate': silentUpdate,
    });
    return res ?? false;
  }

  Future<void> cancel(int id) async {
    await _invoke<bool>('cancel', {'id': id});
  }

  Future<void> cancelAllAlerts() async {
    await _invoke<bool>('cancelAllAlerts');
  }

  Future<bool> startService({required String title, required String body}) async =>
      (await _invoke<bool>('startService', {'title': title, 'body': body})) ?? false;

  Future<bool> updateService({required String title, required String body}) async =>
      (await _invoke<bool>('updateService', {'title': title, 'body': body})) ?? false;

  Future<void> stopService() async {
    await _invoke<bool>('stopService');
  }

  Future<bool> serviceRunning() async => (await _invoke<bool>('serviceRunning')) ?? false;

  /// Actions (taps / buttons) that arrived while Dart was not listening.
  Future<List<Map<String, dynamic>>> consumePending() async {
    final res = await _invoke<List<dynamic>>('consumePending');
    final out = <Map<String, dynamic>>[];
    if (res is List) {
      for (final e in res) {
        if (e is Map) {
          final m = <String, dynamic>{};
          e.forEach((k, v) {
            m['$k'] = v;
          });
          out.add(m);
        }
      }
    }
    return out;
  }

  Future<T?> _invoke<T>(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } catch (_) {
      return null;
    }
  }
}
