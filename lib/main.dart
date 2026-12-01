import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/data/session_store.dart';
import 'core/providers.dart';
import 'core/reporting.dart';
import 'features/auth/auth_controller.dart';

Future<void> main() async {
  await runReported(() async {
    WidgetsFlutterBinding.ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    final sessions = SecureSessionStore();
    final restored = await sessions.read();
    runApp(ProviderScope(
      overrides: [
        keyValueStoreProvider.overrideWithValue(PrefsStore(prefs)),
        sessionStoreProvider.overrideWithValue(sessions),
        restoredSessionProvider.overrideWithValue(restored),
      ],
      child: const SarvaMedApp(),
    ));
    if (kDebugMode) debugPrint('SarvaMed started, signed in: ${restored != null}');
  });
}
