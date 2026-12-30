import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/kit/nav_bar.dart';
import 'package:sarvamed/partner/admin/admin_home.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/partner_shell.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/history_screen.dart';
import 'package:sarvamed/partner/pharmacy/order_screen.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';
import 'package:sarvamed/partner/pharmacy/store_settings_screen.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';
import 'package:sarvamed/partner/rider_shell.dart';

import 'rider/rider_test_support.dart' as rider;

/// The Partner shell (the customer app's frame) for each role, and a whole
/// pharmacy order in sample mode, from the queue to the rider.
final _now = DateTime.utc(2026, 12, 23, 10, 0);

Widget _app(FakePartnerApi api, Widget home, {KeyValueStore? store}) => ProviderScope(
      overrides: [
        partnerApiProvider.overrideWithValue(api),
        clockProvider.overrideWithValue(() => _now),
        sampleDataProvider.overrideWith((ref) => true),
        if (store != null) keyValueStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(home: home),
    );

Future<void> _settle(WidgetTester tester, {int times = 8}) async {
  for (var i = 0; i < times; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _t(String s) => find.textContaining(s, findRichText: true);

/// A footer tab by its spoken name (the footer draws icons only).
Finder _tab(String label) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label && w.properties.button == true);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  testWidgets('pharmacy: Orders, History and Store under the customer footer', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app(FakePartnerApi(clock: () => _now), const PharmacyHome()));
    await _settle(tester);
    expect(find.byType(PartnerShell), findsOneWidget);
    expect(find.byType(AppFooter), findsOneWidget);
    expect(_t('Search orders'), findsOneWidget);
    expect(_t('Asha Patel'), findsOneWidget);
    // History is built the first time it opens.
    expect(find.byType(StoreHistoryScreen), findsNothing);

    await tester.tap(_tab('History'));
    await _settle(tester);
    expect(find.byType(StoreHistoryScreen), findsOneWidget);
    expect(_t('Every order of your store'), findsOneWidget);

    await tester.tap(_tab('Store'));
    await _settle(tester);
    expect(find.byType(StoreSettingsScreen), findsOneWidget);
    expect(_t('Shree Medical Store'), findsOneWidget);
    expect(_t('Sign out'), findsOneWidget);

    await tester.tap(_tab('Orders'));
    await _settle(tester);
    expect(_t('Asha Patel'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('pharmacy on a wide screen: a side menu instead of the footer', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(FakePartnerApi(clock: () => _now), const PharmacyHome()));
    await _settle(tester);
    expect(find.byType(AppFooter), findsNothing);
    expect(find.text('History'), findsOneWidget);
    await tester.tap(find.text('History'));
    await _settle(tester);
    expect(find.byType(StoreHistoryScreen), findsOneWidget);
    await _done(tester);
  });

  testWidgets('admin: four tabs in the glass tab bar on a phone', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app(FakePartnerApi(role: 'admin', clock: () => _now), const AdminHome()));
    await _settle(tester);
    expect(find.byType(FloatingNavBar), findsOneWidget);
    for (final l in ['Today', 'Orders', 'Stores', 'Riders']) {
      expect(_tab(l), findsOneWidget);
    }
    await _done(tester);
  });

  testWidgets('rider: Deliveries and Today, titled by the shell, with the menu (and sign-out in it) in the header', (tester) async {
    rider.phone(tester);
    final api = RiderSampleApi(clock: () => rider.riderTestNow, withOffer: false);
    await tester.pumpWidget(rider.riderApp(const RiderShell(), api));
    await rider.settle(tester);
    expect(find.byType(RiderHome), findsOneWidget);
    expect(find.byType(RiderToday), findsNothing);
    expect(find.byType(PartnerPage), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is PartnerHeaderButton && w.label == 'Menu'), findsOneWidget, reason: 'sign out is in the menu');

    await tester.tap(_tab('Today'));
    await rider.settle(tester);
    expect(find.byType(RiderToday), findsOneWidget);
    // Deliveries stays alive behind Today (its tracker and polling go on).
    expect(find.byType(RiderHome, skipOffstage: false), findsOneWidget);
    await rider.finish(tester);
  });

  testWidgets('sample mode: a late prescription opens from the queue and is verified', (tester) async {
    _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const PharmacyHome(), store: InMemoryStore()));
    await _settle(tester);

    // New: the late one is red, open it.
    expect(_t('Late'), findsOneWidget);
    await tester.tap(_t('Asha Patel'));
    await _settle(tester);
    expect(find.byType(StoreOrderScreen), findsOneWidget);

    // Verify, signed by the pharmacist.
    await tester.tap(_t('Verify prescription'));
    await _settle(tester, times: 4);
    await tester.enterText(find.byType(TextField).at(0), 'R. Mehta');
    await tester.enterText(find.byType(TextField).at(1), 'GJ-12345');
    await tester.pump();
    await tester.tap(find.text('Verify'));
    await _settle(tester);
    expect(api.calls.where((c) => c.endsWith('/verify')), hasLength(1));
    expect(_t('Send prices'), findsOneWidget);
    await _done(tester);
  });
}
