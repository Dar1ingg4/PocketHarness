import 'package:flutter/services.dart';

/// Snapshot of what the phone allows right now (from the Android host channel).
class HostStatus {
  const HostStatus({
    this.screen = false,
    this.accessibility = false,
    this.shell = true,
    this.openApp = true,
    this.width = 0,
    this.height = 0,
    this.model = '',
    this.android = '',
  });

  final bool screen;
  final bool accessibility;
  final bool shell;
  final bool openApp;
  final int width;
  final int height;
  final String model;
  final String android;

  factory HostStatus.fromMap(dynamic raw) {
    final m = raw is Map ? raw : const {};
    int asInt(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
    return HostStatus(
      screen: m['screen'] == true,
      accessibility: m['accessibility'] == true,
      shell: m['shell'] != false,
      openApp: m['openApp'] != false,
      width: asInt(m['width']),
      height: asInt(m['height']),
      model: '${m['model'] ?? ''}',
      android: '${m['android'] ?? ''}',
    );
  }

  Map<String, dynamic> toMap() => {
        'screen': screen,
        'accessibility': accessibility,
        'shell': shell,
        'openApp': openApp,
        'width': width,
        'height': height,
        'model': model,
        'android': android,
      };
}

/// Failure reported by the native host dispatcher (`HostException.code`).
class HostNativeException implements Exception {
  HostNativeException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => '$code: $message';
}

/// Bridge to the Android side of host mode. Widget tests inject a fake.
abstract class HostNativeApi {
  Future<HostStatus> status();

  /// Shows the Android screen-capture consent dialog; true when sharing started.
  Future<bool> requestScreen();

  Future<bool> stopScreen();

  Future<bool> openAccessibilitySettings();

  /// Opens Android's App info page (for "Allow restricted settings").
  Future<bool> openAppInfoSettings();

  Future<Map<String, dynamic>> command(String method, Map<String, dynamic> params);
}

/// The real implementation over the `dev.pocketharness.app/host` channel.
class HostNative implements HostNativeApi {
  HostNative._();

  static const MethodChannel channel = MethodChannel('dev.pocketharness.app/host');
  static final HostNative instance = HostNative._();

  @override
  Future<HostStatus> status() async {
    try {
      final res = await channel.invokeMethod('status');
      return HostStatus.fromMap(res);
    } on PlatformException catch (e) {
      throw HostNativeException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      return const HostStatus();
    }
  }

  @override
  Future<bool> requestScreen() async {
    try {
      return await channel.invokeMethod<bool>('requestScreen') ?? false;
    } on PlatformException catch (e) {
      throw HostNativeException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      throw HostNativeException('not_supported', 'Host mode is available only in the Android app');
    }
  }

  @override
  Future<bool> stopScreen() async {
    try {
      return await channel.invokeMethod<bool>('stopScreen') ?? false;
    } on PlatformException catch (e) {
      throw HostNativeException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openAccessibilitySettings() async {
    try {
      return await channel.invokeMethod<bool>('openAccessibilitySettings') ?? false;
    } on PlatformException catch (e) {
      throw HostNativeException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      throw HostNativeException('not_supported', 'Host mode is available only in the Android app');
    }
  }

  @override
  Future<bool> openAppInfoSettings() async {
    try {
      return await channel.invokeMethod<bool>('openAppInfo') ?? false;
    } on PlatformException catch (e) {
      throw HostNativeException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      throw HostNativeException('not_supported', 'Host mode is available only in the Android app');
    }
  }

  @override
  Future<Map<String, dynamic>> command(String method, Map<String, dynamic> params) async {
    try {
      final res = await channel.invokeMethod('command', {'method': method, 'params': params});
      if (res is Map) return Map<String, dynamic>.from(res);
      return <String, dynamic>{};
    } on PlatformException catch (e) {
      throw HostNativeException(e.code, e.message ?? e.code);
    } on MissingPluginException {
      throw HostNativeException('not_supported', 'Host mode is available only in the Android app');
    }
  }
}
