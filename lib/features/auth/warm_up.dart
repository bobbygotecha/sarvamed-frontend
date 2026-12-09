import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../native/data/doses.dart';
import '../../native/data/family.dart';
import '../../native/data/orders.dart';

/// Starts loading what Home shows while the sign-in animation plays, so Home
/// opens already filled. These providers drop their data when nothing
/// watches them, so they're held for a few seconds, until Home takes over.
void warmHome(WidgetRef ref) {
  final subs = <ProviderSubscription<Object?>>[
    ref.listenManual(meProvider, (_, __) {}),
    ref.listenManual(familyProvider, (_, __) {}),
    ref.listenManual(ordersProvider, (_, __) {}),
    ref.listenManual(dosesProvider, (_, __) {}),
  ];
  Timer(const Duration(seconds: 8), () {
    for (final s in subs) {
      s.close();
    }
  });
}
