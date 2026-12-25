import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/data/session_store.dart';
import 'core/device/app_lock.dart';
import 'core/device/device_sync.dart';
import 'core/device/fcm_push.dart';
import 'core/device/push.dart';
import 'core/device/reminders.dart';
import 'core/device/sounds.dart';
import 'core/i18n.dart';
import 'core/live_config.dart';
import 'core/providers.dart';
import 'core/reporting.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/auth_repository.dart';
import 'native/kit/native_dialogs.dart';

void main() {
  runReported(() async {
    WidgetsFlutterBinding.ensureInitialized();
    trackTaps();
    Reminders.enabled = true;
    AppLock.enabled = true;
    Sounds.enabled = true;
    DeviceSync.enabled = defaultTargetPlatform == TargetPlatform.iOS;
    final prefs = await SharedPreferences.getInstance();
    try {
      appVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {}
    await loadLanguage(PrefsStore(prefs));
    await AppLock.load(PrefsStore(prefs));
    // Push starts only when the build has the Firebase files (and, on iOS,
    // SARVAMED_IOS_PUSH is set); otherwise it stays off (docs/PUSH.md).
    final push = await FcmPush.start().timeout(const Duration(seconds: 5), onTimeout: () => const NoPush());
    final sessions = SecureSessionStore();
    var restored = await sessions.read();
    // CI's simulator check opens the app already signed in to the sample
    // account, so the screenshot shows Home and the tab bar.
    if (restored == null && const bool.fromEnvironment('SARVAMED_DEMO_SIGNED_IN')) {
      restored = const AuthSession(mobile: '9876543210', accessToken: 'demo', name: 'Ananya Sharma');
    }
    runApp(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(PrefsStore(prefs)),
        // The real server, unless the build or the tester chose sample data.
        // CI's simulator check runs on sample data.
        sampleDataProvider.overrideWith((ref) =>
            AppConfig.buildSample ??
            (const bool.fromEnvironment('SARVAMED_DEMO_SIGNED_IN') || (AppConfig.testerSwitch && prefs.getString(AppConfig.dataSourceKey) == 'sample'))),
        sessionStoreProvider.overrideWithValue(sessions),
        restoredSessionProvider.overrideWithValue(restored),
        customerPushProvider.overrideWithValue(push),
      ],
      child: const SarvaMedApp(),
    ));
    if (kDebugMode) debugPrint('SarvaMed started, signed in: ${restored != null}');
  });
}
