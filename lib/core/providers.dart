import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'data/key_value_store.dart';

/// Overridden in tests and in `main` when something other than the default
/// is needed.
final appConfigProvider = Provider<AppConfig>((ref) => const AppConfig());

final keyValueStoreProvider = Provider<KeyValueStore>((ref) => InMemoryStore());

/// The current time, so tests can fix it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
