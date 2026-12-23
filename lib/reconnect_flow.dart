import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'app_settings.dart';
import 'device_identity.dart';
import 'models.dart';
import 'platform_native.dart';
import 'saved_hosts.dart';

/// Outcome of a silent sign-in with the device key stored for a host.
class ReloginResult {
  const ReloginResult.approved() : approved = true, error = null;
  const ReloginResult.denied(this.error) : approved = false;

  final bool approved;

  /// `password_required` when the PC does not let the device in (still on
  /// hold after Stop, or the access was revoked), or a transport error.
  final String? error;
}

/// One sign-in attempt per host at a time: Home (behind the open session) and
/// the session screen may both ask to reconnect after the same Stop.
final Map<String, Future<ReloginResult>> _inFlightRelogin = {};

/// Signs back in to [baseUrl] with the device key saved for it (no password).
///
/// On success the token is applied to [client] (when given), its permission
/// scopes and harness info are refreshed, the connection is saved and the
/// "stopped on the PC" hold is cleared. Only `/api/auth/login` (public) is
/// called while the PC still refuses the device, so the PC overlay does not
/// light up until the sign-in actually succeeds.
Future<ReloginResult> reloginWithSavedDevice(
  SharedPreferences prefs, {
  required String baseUrl,
  ApiClient? client,
  http.Client? httpClient,
}) {
  final key = normalizeBridgeAddress(baseUrl).toLowerCase();
  final running = _inFlightRelogin[key];
  if (running != null) return running;
  final attempt = _reloginWithSavedDevice(prefs, baseUrl: baseUrl, client: client, httpClient: httpClient);
  final tracked = attempt.whenComplete(() {
    _inFlightRelogin.remove(key);
  });
  _inFlightRelogin[key] = tracked;
  return tracked;
}

Future<ReloginResult> _reloginWithSavedDevice(
  SharedPreferences prefs, {
  required String baseUrl,
  ApiClient? client,
  http.Client? httpClient,
}) async {
  final clientId = await DeviceIdentityStore.clientId(prefs);
  final resolved = await DeviceIdentityStore.resolveWithInfo(prefs, baseUrl, httpClient: httpClient);
  final cred = resolved.credential;
  final info = resolved.info;
  final saved = ConnectionStore.load(prefs);
  final sameHost = saved != null && normalizeBridgeAddress(saved.baseUrl) == normalizeBridgeAddress(baseUrl);
  final token = cred?.token ?? (sameHost ? saved.token : null);

  AccessPollResult res;
  try {
    res = await ApiClient.login(
      baseUrl: baseUrl,
      clientId: clientId,
      token: token,
      httpClient: httpClient,
    );
  } catch (e) {
    return ReloginResult.denied(e.toString());
  }
  if (res.status != 'approved' || res.token == null) {
    return ReloginResult.denied(res.status == 'password_required' ? 'password_required' : res.status);
  }

  final newToken = res.token!;
  final target = client ?? ApiClient(baseUrl: baseUrl, token: newToken, scopes: res.scopes);
  target.token = newToken;

  String? hostname = sameHost ? saved.hostname : null;
  try {
    hostname = (await target.health()).hostname;
  } catch (_) {
    // Keep the known hostname; the sign-in itself succeeded.
  }
  try {
    target.applyAccess(await target.authMe());
  } catch (_) {
    target.applyAccess(AccessInfo(
      scopes: res.scopes,
      deviceId: res.deviceId,
      name: saved?.deviceName ?? '',
      remembered: res.remembered,
    ));
  }

  await ConnectionStore.save(
    prefs,
    SavedConnection(
      baseUrl: target.baseUrl,
      token: newToken,
      hostname: hostname,
      scopes: target.scopes,
      deviceName: saved?.deviceName,
      isMaster: false,
    ),
  );
  await DeviceIdentityStore.save(prefs, target.baseUrl, deviceId: res.deviceId, token: newToken, hostId: info?.hostId);
  final hostId = info?.hostId ?? '';
  if (hostId.isNotEmpty) {
    final net = await NativePlatform.networkType();
    await HostAddressBook.remember(prefs, hostId, target.baseUrl, net);
    await HostStore.setHostId(prefs, target.baseUrl, hostId);
  }
  await StopHoldStore.clear(prefs, target.baseUrl);

  if (client == null) target.close();
  return const ReloginResult.approved();
}
