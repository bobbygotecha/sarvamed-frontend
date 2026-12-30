import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_config.dart';
import 'core/data/session_store.dart';
import 'core/i18n.dart';
import 'core/live_config.dart';
import 'core/providers.dart';
import 'core/reporting.dart';
import 'features/auth/auth_controller.dart';
import 'partner/fcm_push.dart';
import 'partner/partner_app.dart';
import 'partner/push.dart';

/// SarvaMed Partner: the app for pharmacies and delivery partners.
///
///   flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
///   flutter build web -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
///
/// SARVAMED_APP picks the app: `partner` (every role, com.sarvamed.partner on
/// Android), `pharmacy` (SarvaMed Pharmacy, stores only) or `rider` (SarvaMed
/// Rider, delivery partners only), each with its own app id and name once
/// `SARVAMED_APP=<app> bash tool/patch_platforms.sh` has run (see
/// docs/TEST_ON_ONE_PHONE.md and lib/partner/partner_config.dart).
void main() {
  runReported(() async {
    WidgetsFlutterBinding.ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    try {
      appVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {}
    await loadLanguage(PrefsStore(prefs));
    final sessions = SecureSessionStore();
    final restored = await sessions.read();
    // Firebase push when the build has its files; otherwise (and on the web) none.
    final push = await FcmPush.start();
    runApp(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(PrefsStore(prefs)),
        // The real server unless the build asks for sample data.
        sampleDataProvider.overrideWith((ref) => AppConfig.buildSample ?? false),
        sessionStoreProvider.overrideWithValue(sessions),
        restoredSessionProvider.overrideWithValue(restored),
        partnerPushProvider.overrideWithValue(push),
      ],
      child: const PartnerApp(),
    ));
  });
}
