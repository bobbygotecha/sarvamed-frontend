import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/kit/kit.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/order_screen.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_data.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';
import 'package:sarvamed/partner/pharmacy/quote_editor.dart';
import 'package:sarvamed/partner/pharmacy/store_settings_screen.dart';

import '../helpers.dart';

/// Pixel checks for the Partner app's pharmacy screens on sample data: the
/// queue (phone and counter PC), orders, the quote, the rider sheet and the
/// store settings. Like screens_golden_test.dart: a missing image skips the
/// check, and a run with "[update goldens]" (or a dispatched run) renders
/// them into the screen-shots artifact; commit them to test/golden/goldens
/// to turn the checks on.
final _now = DateTime.utc(2026, 12, 23, 10, 0);

const _phone = Size(393, 852);
const _desk = Size(1280, 800);

final _screens = <String, (Size, Widget Function())>{
  'PartnerQueue': (_phone, () => const PharmacyHome()),
  'PartnerQueueToPack': (_phone, () => const PharmacyHome(initialTab: QueueTab.toPack)),
  'PartnerQueueDesktop': (_desk, () => const PharmacyHome()),
  'PartnerOrderNew': (_phone, () => const StoreOrderScreen(orderId: 'a1f3c9e2-0001-4c1a-9a51-000000000001')),
  'PartnerOrderPaid': (_phone, () => const StoreOrderScreen(orderId: 'f6a4b2c8-0006-4c1a-9a51-000000000006')),
  'PartnerOrderDeclined': (_phone, () => const StoreOrderScreen(orderId: 'd5f9b3c7-0010-4c1a-9a51-000000000010')),
  'PartnerQuote': (_phone, () => const _QuoteFor('c3e9a7b4-0003-4c1a-9a51-000000000003')),
  'PartnerAssignSheet': (_phone, () => const Scaffold(backgroundColor: Colors.white, body: SafeArea(child: RiderPicker()))),
  'PartnerStore': (_phone, () => const StoreSettingsScreen()),
};

/// The quote editor for an order once it has loaded.
class _QuoteFor extends ConsumerWidget {
  const _QuoteFor(this.id);
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(storeOrderProvider(id)).valueOrNull;
    return o == null ? const SizedBox() : QuoteEditor(order: o);
  }
}

void main() {
  setUpAll(loadAppFonts);

  for (final e in _screens.entries) {
    final file = File('test/golden/goldens/${e.key}.png');
    testWidgets('${e.key} looks as approved', skip: !file.existsSync() && !autoUpdateGoldenFiles, (tester) async {
      tester.view.physicalSize = e.value.$1;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          partnerApiProvider.overrideWithValue(FakePartnerApi(clock: () => _now)),
          clockProvider.overrideWithValue(() => _now),
        ],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(fontFamily: kFont), home: e.value.$2()),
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
