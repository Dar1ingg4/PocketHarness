import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_harness/update_center.dart';
import 'package:pocket_harness/updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a normal build still talks to the release feed', () {
    expect(kPlayBuild, isFalse);
  });

  test('play build never checks GitHub Releases and never lights the update indicator', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var calls = 0;
    final center = UpdateCenter(
      playBuild: true,
      currentVersion: () async => '2.5.0',
      check: ({String? currentVersion}) async {
        calls++;
        return const UpdateCheckResult(
          currentVersion: '2.5.0',
          release: ReleaseInfo(version: '9.9.9', tag: 'v9.9.9'),
        );
      },
    );

    final r = await center.checkNow(prefs);
    expect(r.release, isNull);
    expect(r.error, isNull);
    expect(r.currentVersion, '2.5.0');
    expect(calls, 0);
    expect(center.hasUpdate, isFalse);

    // Opening a menu (refreshIfStale) stays quiet too, even with a cached release.
    await prefs.setString(kUpdateCachedReleaseKey, '{"version":"9.9.9","tag":"v9.9.9"}');
    await center.refreshIfStale(prefs);
    expect(calls, 0);
    expect(center.hasUpdate, isFalse);
  });
}
