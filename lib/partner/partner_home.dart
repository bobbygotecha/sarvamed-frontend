import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import '../native/kit/kit.dart';
import 'admin/admin_home.dart';
import 'partner_config.dart';
import 'partner_providers.dart';
import 'pharmacy/pharmacy_home.dart';
import 'push.dart';
import 'rider/rider_home.dart';

/// Opens the screens of the signed-in role: a medical store gets the
/// pharmacy screens, a delivery partner the rider screens (on a phone; the
/// website is for the pharmacy counter), the SarvaMed team the admin
/// screens (website first, also on a phone).
class PartnerHome extends ConsumerWidget {
  const PartnerHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A tapped notification: the role's home opens its order.
    ref.listen(partnerPushOpenedProvider, (_, next) {
      final id = next.valueOrNull;
      if (id != null) ref.read(pushOpenedOrderProvider.notifier).state = id;
    });
    // Keeps the server's copy of the push token current.
    ref.listen(partnerTokenRefreshProvider, (_, __) {});
    final auth = ref.watch(authStateProvider);
    final key = auth.session?.mobile ?? '';
    // Signed in as a store, a rider or an admin: register this phone for push.
    final app = ref.watch(partnerAppKindProvider);
    ref.listen(partnerMeProvider(key), (_, next) {
      final m = next.valueOrNull;
      if (m == null || wrongAppMessage(app, m.role) != null) return;
      if (m.isPharmacy || m.isRider || m.isAdmin) registerPartnerDevice(ref);
    });
    final me = ref.watch(partnerMeProvider(key));
    return me.when(
      loading: () => const Scaffold(backgroundColor: kBg, body: Center(child: CupertinoActivityIndicator())),
      error: (e, _) => PartnerMessage(
        child: LoadError(e, onRetry: () => ref.invalidate(partnerMeProvider(key))),
      ),
      data: (m) {
        // The Pharmacy or Rider app with another role's number: back to
        // sign-in, saying which app to use.
        final wrong = wrongAppMessage(app, m.role);
        if (wrong != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted || ref.read(partnerSignInNoticeProvider) == wrong) return;
            ref.read(partnerSignInNoticeProvider.notifier).state = wrong;
            partnerSignOut(ref);
          });
          return const Scaffold(backgroundColor: kBg, body: Center(child: CupertinoActivityIndicator()));
        }
        if (m.isAdmin) return const AdminHome();
        if (m.isPharmacy) return const PharmacyHome();
        if (m.isRider && kIsWeb) {
          return const PartnerMessage(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.two_wheeler_rounded, size: 44, color: kSapphire),
              SizedBox(height: 12),
              T('Use the Android app for deliveries', size: 18, w: 800, align: TextAlign.center),
              SizedBox(height: 8),
              T('Offers, pickups and live location need the SarvaMed Partner app on your phone. This website is for pharmacy counters.',
                  size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
            ]),
          );
        }
        if (m.isRider) return const RiderHome();
        return const PartnerMessage(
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

/// A message in the middle of the screen, with a way to sign out
/// ([partnerSignOut], the app's one sign-out).
class PartnerMessage extends ConsumerWidget {
  const PartnerMessage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        backgroundColor: kBg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  child,
                  const SizedBox(height: 20),
                  LinkButton('Sign out', onTap: () => partnerSignOut(ref)),
                ]),
              ),
            ),
          ),
        ),
      );
}
