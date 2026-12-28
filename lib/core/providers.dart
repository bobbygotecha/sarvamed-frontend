import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import 'api/api_client.dart';
import 'api/fake_api.dart';
import 'api/http_api.dart';
import 'config/app_config.dart';
import 'data/key_value_store.dart';
import 'data/session_store.dart';

/// Overridden in tests and in `main` when something other than the default
/// is needed.
/// True to run on sample data. main() sets it from the build and the saved
/// choice; tests keep the default, sample data.
final sampleDataProvider = StateProvider<bool>((ref) => const AppConfig().useSampleData);

final appConfigProvider = Provider<AppConfig>((ref) => AppConfig(useSampleData: ref.watch(sampleDataProvider)));

/// True while the app runs on sample data. Screens fall back to sample
/// content only then; against the real server an error stays an error.
final sampleModeProvider = Provider<bool>((ref) => ref.watch(appConfigProvider).useSampleData);

/// Flags and cached values. `main` swaps in [PrefsStore] so they persist.
final keyValueStoreProvider = Provider<KeyValueStore>((ref) => InMemoryStore());

/// Where the session is kept. `main` swaps in [SecureSessionStore].
final sessionStoreProvider = Provider<SessionStore>((ref) => InMemorySessionStore());

/// The current time, so tests can fix it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// A random id made on first launch and kept, so the server can tell this
/// phone's session and push token apart from others.
final deviceIdProvider = Provider<String>((ref) {
  final store = ref.watch(keyValueStoreProvider);
  final saved = store.getString('deviceId');
  if (saved != null) return saved;
  final r = Random.secure();
  String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  final id = '${hex(8)}-${hex(4)}-4${hex(3)}-${hex(4)}-${hex(12)}';
  store.setString('deviceId', id);
  return id;
});

/// The real API client (also used by sign-in when sample data is off).
final httpApiProvider = Provider<HttpApi>((ref) {
  final config = ref.watch(appConfigProvider);
  return HttpApi(baseUrl: config.apiBaseUrl, auth: ref.watch(authStateProvider), deviceId: ref.watch(deviceIdProvider));
});

/// Whether someone is signed in. It changes only on sign-in and sign-out, so
/// the account's data providers watch it: what was loaded (or failed with
/// "not signed in") before a sign-in is fetched again after it. Without this,
/// anything kept alive from app launch, like the home screen widget sync,
/// held a signed-out error until the app restarted.
final signedInProvider = Provider<bool>((ref) {
  final auth = ref.watch(authStateProvider);
  final now = auth.signedIn;
  void changed() {
    if (auth.signedIn != now) ref.invalidateSelf();
  }

  auth.addListener(changed);
  ref.onDispose(() => auth.removeListener(changed));
  return now;
});

/// The backend the app talks to: the in-memory [FakeApi] with sample data,
/// or the real server when `SARVAMED_SAMPLE_DATA=false`.
final apiClientProvider = Provider<ApiClient>((ref) {
  // Sample data lives in today's time, so doses and slots are for today.
  if (ref.watch(appConfigProvider).useSampleData) return FakeApi(clock: DateTime.now);
  return ref.watch(httpApiProvider);
});
