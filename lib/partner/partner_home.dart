import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import '../native/kit/kit.dart';
import 'partner_providers.dart';
import 'pharmacy/pharmacy_home.dart';
import 'rider/rider_home.dart';

/// Opens the screens of the signed-in role: a medical store gets the
/// pharmacy screens, a delivery partner the rider screens.
class PartnerHome extends ConsumerWidget {
  const PartnerHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    final key = auth.session?.mobile ?? '';
    final me = ref.watch(partnerMeProvider(key));
    return me.when(
      loading: () => const Scaffold(backgroundColor: kBg, body: Center(child: CupertinoActivityIndicator())),
      error: (e, _) => _Message(
        child: LoadError(e, onRetry: () => ref.invalidate(partnerMeProvider(key))),
      ),
      data: (m) {
        if (m.isPharmacy) return const PharmacyHome();
        if (m.isRider) return const RiderHome();
        return const _Message(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            T('This app is for pharmacies and delivery partners', size: 18, w: 800, align: TextAlign.center),
            SizedBox(height: 8),
            T('This number is not registered as a pharmacy or a delivery partner. Customers use the SarvaMed app.',
                size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
          ]),
        );
      },
    );
  }
}

class _Message extends ConsumerWidget {
  const _Message({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        backgroundColor: kBg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              child,
              const SizedBox(height: 20),
              LinkButton('Sign out', onTap: () => ref.read(authStateProvider).signOut()),
            ]),
          ),
        ),
      );
}
