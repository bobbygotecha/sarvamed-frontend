import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/kit/kit.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/order_screen.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';
import 'package:sarvamed/partner/pharmacy/store_settings_screen.dart';

import '../helpers.dart';

/// Pixel checks for the Partner app's pharmacy screens on sample data. Like
/// screens_golden_test.dart: a missing image skips the check, and a run with
/// "[update goldens]" (or a dispatched run) renders them.
final _now = DateTime.utc(2026, 12, 23, 10, 0);

final _screens = <String, Widget Function()>{
  'PartnerQueue': () => const PharmacyHome(),
  'PartnerOrderNew': () => const StoreOrderScreen(orderId: 'a1f3c9e2-0001-4c1a-9a51-000000000001'),
  'PartnerOrderPaid': () => const StoreOrderScreen(orderId: 'f6a4b2c8-0006-4c1a-9a51-000000000006'),
  'PartnerStore': () => const StoreSettingsScreen(),
};

void main() {
  setUpAll(loadAppFonts);

  for (final e in _screens.entries) {
    final file = File('test/golden/goldens/${e.key}.png');
    testWidgets('${e.key} looks as approved', skip: !file.existsSync() && !autoUpdateGoldenFiles, (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          partnerApiProvider.overrideWithValue(FakePartnerApi(clock: () => _now)),
          clockProvider.overrideWithValue(() => _now),
        ],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: kFont), home: e.value()),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      tester.takeException();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
