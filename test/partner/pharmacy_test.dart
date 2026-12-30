import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/history_screen.dart';
import 'package:sarvamed/partner/pharmacy/order_screen.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_data.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';
import 'package:sarvamed/partner/pharmacy/store_settings_screen.dart';

final _now = DateTime.utc(2026, 12, 23, 10, 0);

// Sample orders of FakePartnerApi.
const _late = 'a1f3c9e2-0001-4c1a-9a51-000000000001'; // uploaded 8 min ago
const _verified = 'c3e9a7b4-0003-4c1a-9a51-000000000003';
const _paid = 'f6a4b2c8-0006-4c1a-9a51-000000000006';

Widget _app(FakePartnerApi api, Widget home, {KeyValueStore? store}) => ProviderScope(
      overrides: [
        partnerApiProvider.overrideWithValue(api),
        clockProvider.overrideWithValue(() => _now),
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

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  group('StoreOrder', () {
    StoreOrder o(String status, {String pay = '', int minutes = 0}) => StoreOrder({
          'publicId': 'abcdef12-3456',
          'status': status,
          'paymentMethod': pay,
          'createdAt': _now.subtract(Duration(minutes: minutes)).toIso8601String(),
        });

    test('falls into the right tab', () {
      expect(o('uploaded').tab, QueueTab.fresh);
      expect(o('verified').tab, QueueTab.fresh);
      expect(o('quoted').tab, QueueTab.waiting);
      expect(o('approved', pay: 'online').tab, QueueTab.waiting);
      expect(o('approved', pay: 'cash').tab, QueueTab.toPack);
      expect(o('paid').tab, QueueTab.toPack);
      expect(o('packed').tab, QueueTab.outForDelivery);
      expect(o('out_for_delivery').tab, QueueTab.outForDelivery);
      for (final s in ['delivered', 'cancelled', 'rejected', 'declined']) {
        expect(o(s).tab, QueueTab.done);
      }
    });

    test('is late after five minutes unverified', () {
      expect(o('uploaded', minutes: 4).isLate(_now), isFalse);
      expect(o('uploaded', minutes: 5).isLate(_now), isTrue);
      expect(o('verified', minutes: 30).isLate(_now), isFalse);
      expect(o('uploaded').shortId, 'ABCDEF12');
    });

    test('quote total follows the server', () {
      final lines = [
        QuoteLine(name: 'Dolo 650', qty: 10, price: '2.80'),
        QuoteLine(name: 'Rare syrup', available: false),
        QuoteLine(name: 'Azithral 500', qty: 3, price: '23.50', genericName: 'Azithromycin', genericPrice: '15'),
      ];
      expect(quoteTotalPaise(lines, '20'), 2800 + 7050 + 2000);
      expect(lines[1].toJson(), {'medicineName': 'Rare syrup', 'qty': 1, 'status': 'unavailable', 'unavailable': true});
      expect(lines[2].toJson()['substitute'], {'medicineName': 'Azithromycin', 'price': '15'});
    });
  });

  testWidgets('the queue shows new prescriptions with their wait, late ones in red', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const PharmacyHome()));
    await _settle(tester);
    expect(_t('Asha Patel'), findsOneWidget);
    expect(_t('Ravi Shah'), findsOneWidget);
    expect(_t('Meena Joshi'), findsOneWidget);
    expect(_t('8 min'), findsOneWidget);
    expect(_t('Late'), findsOneWidget);
    expect(_t('Nisha Rao'), findsNothing);

    await tester.ensureVisible(_t('To pack'));
    await tester.pump();
    await tester.tap(_t('To pack'));
    await _settle(tester, times: 2);
    expect(_t('Nisha Rao'), findsOneWidget);
    expect(_t('Farhan Ali'), findsOneWidget); // cash, approved
    expect(_t('Asha Patel'), findsNothing);

    await tester.ensureVisible(_t('Done'));
    await tester.pump();
    await tester.tap(_t('Done'));
    await _settle(tester, times: 2);
    expect(_t('Pooja Mehta'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('verifying remembers the pharmacist on this phone', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    final store = InMemoryStore();
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _late), store: store));
    await _settle(tester);
    expect(_t('Asha Patel'), findsWidgets);
    await tester.tap(_t('Verify prescription'));
    await _settle(tester, times: 4);
    await tester.enterText(find.byType(TextField).at(0), 'R. Mehta');
    await tester.enterText(find.byType(TextField).at(1), 'GJ-12345');
    await tester.pump();
    await tester.tap(find.text('Verify'));
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_late/verify'));
    expect(store.getString('pharmacist_name'), 'R. Mehta');
    expect(store.getString('pharmacist_reg_no'), 'GJ-12345');
    expect(_t('Send prices'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('rejecting asks for a reason: a ready note', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _late)));
    await _settle(tester);
    await tester.tap(find.text('Reject'));
    await _settle(tester, times: 4);
    for (final p in ['Prescription expired', 'Doctor’s signature missing', 'Not readable', 'Not a prescription', 'Medicine not sold here']) {
      expect(_t(p), findsOneWidget);
    }
    await tester.tap(_t('Not readable'));
    await tester.pump();
    await tester.tap(find.text('Reject').last);
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_late/reject'));
    expect(api.bodies[api.calls.lastIndexOf('POST /medical/orders/$_late/reject')], {'reasonCode': 'unclear_image', 'note': 'Not readable'});
    expect(_t('Rejected: Not readable'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('rejecting with “Other reason” needs the store’s own words', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _late)));
    await _settle(tester);
    await tester.tap(find.text('Reject'));
    await _settle(tester, times: 4);
    await tester.tap(_t('Other reason'));
    await tester.pump();
    await tester.tap(find.text('Reject').last);
    await _settle(tester, times: 2);
    expect(_t('Add a note for the customer.'), findsOneWidget);
    expect(api.calls, isNot(contains('POST /medical/orders/$_late/reject')));
    await tester.enterText(find.byType(EditableText).last, 'Two pages are missing');
    await tester.pump();
    await tester.tap(find.text('Reject').last);
    await _settle(tester);
    expect(api.bodies[api.calls.lastIndexOf('POST /medical/orders/$_late/reject')], {'reasonCode': 'other', 'note': 'Two pages are missing'});
    expect(_t('Rejected: Two pages are missing'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('a quote is built from the catalogue and sent', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _verified)));
    await _settle(tester);
    expect(_t('Dr. A. Mehta'), findsOneWidget);
    await tester.tap(_t('Send prices'));
    await _settle(tester, times: 4);
    // Pre-filled from the prescription read: the catalogue match with its price, and a line read by name.
    expect(_t('Filled in from the prescription'), findsOneWidget);
    expect(_t('Pan 40'), findsOneWidget);
    expect(_t('Vitamin syrup'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove').at(1));
    await _settle(tester, times: 2);
    expect(_t('Vitamin syrup'), findsNothing);
    await tester.tap(_t('Add medicine'));
    await _settle(tester, times: 4);
    await tester.enterText(find.byType(EditableText).last, 'dolo');
    await tester.pump(const Duration(milliseconds: 400));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Dolo 650').last);
    await _settle(tester, times: 4);
    expect(_t('From the catalogue'), findsNWidgets(2)); // Pan 40 (read) and Dolo 650
    expect(_t('₹2353.00'), findsWidgets); // 15 × 155.00 + 28.00
    await tester.scrollUntilVisible(_t('Send to customer'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(_t('Send to customer'));
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_verified/quote'));
    expect(_t('Change prices'), findsOneWidget); // back on the order, now quoted
    await _done(tester);
  });

  testWidgets('packing shows the seal code, then a rider is assigned', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _paid)));
    await _settle(tester);
    await tester.tap(_t('Pack order'));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Packed'));
    await _settle(tester);
    expect(_t('SM-'), findsWidgets);
    await tester.tap(find.text('Done'));
    await _settle(tester);
    await tester.tap(_t('Assign rider'));
    await _settle(tester);
    expect(_t('Available'), findsWidgets);
    await tester.tap(_t('Imran Shaikh'));
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_paid/assign-partner'));
    await _done(tester);
  });

  testWidgets('store settings open and close the store', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreSettingsScreen()));
    await _settle(tester);
    expect(_t('Shree Medical Store'), findsOneWidget);
    expect(_t('364002'), findsWidgets);
    expect(_t('Open now'), findsOneWidget);
    await tester.tap(find.byType(CupertinoSwitch).first);
    await _settle(tester);
    expect(api.calls, contains('PUT /medical/store'));
    expect(_t('Closed now'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('history finds an order by patient', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreHistoryScreen()));
    await _settle(tester);
    expect(_t('Asha Patel'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'pooja');
    await _settle(tester, times: 2);
    expect(_t('Pooja Mehta'), findsOneWidget);
    expect(_t('Asha Patel'), findsNothing);
    await _done(tester);
  });
}
