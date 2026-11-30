import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'api/fake_api.dart';
import 'config/app_config.dart';
import 'data/key_value_store.dart';

/// Overridden in tests and in `main` when something other than the default
/// is needed.
final appConfigProvider = Provider<AppConfig>((ref) => const AppConfig());

final keyValueStoreProvider = Provider<KeyValueStore>((ref) => InMemoryStore());

/// The current time, so tests can fix it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The backend the app talks to. Until the real server is connected this is
/// the in-memory [FakeApi], which answers in the shape of the API contract.
final apiClientProvider = Provider<ApiClient>((ref) => FakeApi());
