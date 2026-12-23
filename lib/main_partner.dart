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
import 'partner/partner_app.dart';

/// SarvaMed Partner: the app for pharmacies and delivery partners.
///
///   flutter run --release -t lib/main_partner.dart --dart-define=SARVAMED_APP=partner
///
/// SARVAMED_APP=partner gives the Android build its own app id
/// (com.sarvamed.partner) and name (see docs/PARTNER_APP.md).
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
    runApp(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(PrefsStore(prefs)),
        // The real server unless the build asks for sample data.
        sampleDataProvider.overrideWith((ref) => AppConfig.buildSample ?? false),
        sessionStoreProvider.overrideWithValue(sessions),
        restoredSessionProvider.overrideWithValue(restored),
      ],
      child: const PartnerApp(),
    ));
  });
}
