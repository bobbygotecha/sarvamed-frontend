import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../native/data/doses.dart';
import '../../native/data/family.dart';
import '../../native/data/orders.dart';

/// Starts loading what Home shows while the sign-in animation plays, so Home
/// opens already filled. These providers drop their data when nothing
/// watches them, so they're held for a few seconds, until Home takes over.
/// Held on the app's container, not the login screen, which is gone by then.
void warmHome(ProviderContainer container) {
  final subs = <ProviderSubscription<Object?>>[
    container.listen(meProvider, (_, __) {}),
    container.listen(familyProvider, (_, __) {}),
    container.listen(ordersProvider, (_, __) {}),
    container.listen(dosesProvider, (_, __) {}),
  ];
  Timer(const Duration(seconds: 8), () {
    for (final s in subs) {
      s.close();
    }
  });
}
