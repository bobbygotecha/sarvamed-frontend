import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/admin/admin_data.dart';
import 'package:sarvamed/partner/admin/admin_home.dart';
import 'package:sarvamed/partner/partner_config.dart';
import 'package:sarvamed/partner/partner_home.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/store_session.dart';
import 'package:sarvamed/partner/pharmacy/store_settings_screen.dart';

final _now = DateTime.utc(2026, 12, 23, 10, 0);

// Sample orders of FakeAdminServer.
const _asha = 'a1f3c9e2-0001-4c1a-9a51-000000000001'; // new, stuck, Shree Medical Store
const _sunita = 'd5f9b3c7-0010-4c1a-9a51-000000000010'; // paid online ₹118.50, stuck, a rider declined
const _delivered = 'b4d8f2a6-0008-4c1a-9a51-000000000008';

Widget _app(FakePartnerApi api, Widget home, {List<Override> more = const []}) => ProviderScope(
      overrides: [
        partnerApiProvider.overrideWithValue(api),
        clockProvider.overrideWithValue(() => _now),
        ...more,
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

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

FakePartnerApi _admin() => FakePartnerApi(role: 'admin', clock: () => _now);

Map<String, dynamic> _bodyOf(FakePartnerApi api, String call) => api.bodies[api.calls.lastIndexOf(call)];

void main() {
  group('admin data', () {
    test('money: paise as numbers, rupees as decimal strings, written the Indian way', () {
      expect(paiseFrom(124050), 124050);
      expect(paiseFrom('118.50'), 11850);
      expect(paiseFrom('500'), 500);
      expect(paiseFrom(null), 0);
      expect(inr(0), '₹0');
      expect(inr(124050), '₹1,240.50');
      expect(inr(12345600), '₹1,23,456');
      expect(inr(1000000000), '₹1,00,00,000');
    });

    test('an order with nothing in it still reads', () {
      final o = AdminOrder(const {});
      expect(o.stuck, isFalse);
      expect(o.storeName, '');
      expect(o.timeline, isEmpty);
      expect(o.totalPaise, 0);
      expect(o.refundable, isFalse);
      expect(o.readMedicines, isEmpty);
      final s = AdminStats.from(const {'orders': 3, 'gmv': '1200'});
      expect(s.orders, 3);
      expect(s.gmvPaise, 1200);
      expect(s.stuck, isNull);
    });

    test('timeline entries by the team are marked', () {
      expect(TimelineEntry.from(const {'event': 'cancel', 'actor': {'role': 'admin'}}).byAdmin, isTrue);
      expect(TimelineEntry.from(const {'event': 'reassign_store', 'admin': true}).byAdmin, isTrue);
      expect(TimelineEntry.from(const {'status': 'packed', 'actor': {'role': 'medical', 'name': 'Shree'}}).byAdmin, isFalse);
      expect(TimelineEntry.from(const {'status': 'packed', 'by': 'Shree'}).actor, 'Shree');
      final e = TimelineEntry.from(const {'action': 'cancel', 'actorType': 'admin', 'actorName': 'Neha', 'note': 'x'});
      expect(e.byAdmin, isTrue);
      expect(e.actor, 'Neha');
      expect(e.what, 'cancel');
    });

    test('the orders query sends only what is set', () {
      expect(const AdminOrderQuery().toQuery(), {'page': 1, 'pageSize': 20});
      final q = const AdminOrderQuery(page: 3).copyWith(stuck: true, storeId: 2, q: ' asha ');
      expect(q.page, 1);
      expect(q.toQuery(), {'storeId': 2, 'medicalId': 2, 'q': 'asha', 'stuck': true, 'page': 1, 'pageSize': 20});
      expect(q.copyWith(storeId: null).storeId, isNull);
      expect(q.copyWith(page: 2), isNot(q));
    });
  });

  group('sample admin server', () {
    test('today, stuck orders and the actions with their audit entries', () async {
      final api = _admin();
      final repo = AdminRepo(api);
      final s = await repo.stats();
      expect(s.stuck, 2);
      expect(s.cashWithRidersPaise, 162050);
      expect(s.storesOpen, 2);
      expect(s.ridersOnline, 2);

      final stuck = await repo.orders(const AdminOrderQuery(stuck: true));
      expect(stuck.items.map((o) => o.patientName), ['Asha Patel', 'Sunita Verma']);
      expect(stuck.items.first.timeline, isEmpty); // the list leaves it out

      await repo.reassignStore(_asha, 2);
      final moved = await repo.order(_asha);
      expect(moved.storeName, 'Jivan Pharmacy');
      expect(moved.stuck, isFalse);
      expect(moved.timeline.last.byAdmin, isTrue);

      await repo.cancel(_sunita, reason: 'Customer not reachable', refund: true);
      final cancelled = await repo.order(_sunita);
      expect(cancelled.status, 'cancelled');
      expect(cancelled.refundStatus, 'pending');

      await expectLater(repo.cancel(_delivered, reason: 'x', refund: false), throwsA(isA<ApiException>()));
      await expectLater(repo.reassignStore(_sunita, 2), throwsA(isA<ApiException>())); // only while new
      await expectLater(repo.setStatus('a9c5e1d7-0007-4c1a-9a51-000000000007', status: 'packed', note: 'x'), throwsA(isA<ApiException>()));
      await repo.setStatus('a9c5e1d7-0007-4c1a-9a51-000000000007', status: 'delivered', note: 'Customer confirmed on the phone');
      expect((await repo.order('a9c5e1d7-0007-4c1a-9a51-000000000007')).status, 'delivered');
      await expectLater(repo.cashHandover(21, 100), throwsA(isA<ApiException>())); // not the amount due
      await repo.cashHandover(21, 124050);
      final riders = await repo.riders();
      expect(riders.items.firstWhere((r) => r.id == 21).cashToHandOverPaise, 0);
    });

    test('only an admin may call /admin', () async {
      await expectLater(FakePartnerApi(clock: () => _now).getMap('/admin/stats/today'), throwsA(isA<ApiException>()));
      expect((await _admin().getMap('/me'))['role'], 'admin');
    });
  });

  testWidgets('an admin signs in to the admin screens: today at a glance', (tester) async {
    _size(tester, const Size(393, 852));
    final api = _admin();
    await tester.pumpWidget(_app(api, const PartnerHome()));
    await _settle(tester);
    expect(find.byType(AdminHome), findsOneWidget);
    expect(_t('Orders today'), findsOneWidget);
    expect(_t('₹1,620.50'), findsOneWidget); // cash with riders
    // in the stuck preview, below the numbers (the page ends above the footer)
    await tester.scrollUntilVisible(_t('Asha Patel'), 200, scrollable: find.byType(Scrollable).first);
    expect(_t('Asha Patel'), findsOneWidget);
    expect(api.calls, contains('GET /admin/stats/today'));
    await _done(tester);
  });

  testWidgets('a stuck order is cancelled with a refund, after a confirm', (tester) async {
    _size(tester, const Size(393, 852));
    final api = _admin();
    await tester.pumpWidget(_app(api, const AdminHome()));
    await _settle(tester);
    await tester.scrollUntilVisible(_t('Sunita Verma'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(_t('Sunita Verma'));
    await _settle(tester);
    expect(_t('No rider has accepted it'), findsWidgets);
    expect(_t('Imran Shaikh declined'), findsOneWidget);
    await tester.ensureVisible(find.text('Cancel order'));
    await tester.pump();
    await tester.tap(find.text('Cancel order'));
    await _settle(tester, times: 4);
    expect(_t('Refund the customer'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Customer not reachable');
    await tester.pump();
    await tester.tap(find.text('Next'));
    await _settle(tester, times: 4);
    expect(_t('Cancel this order?'), findsOneWidget);
    expect(_t('Yes, refund ₹118.50'), findsOneWidget);
    await tester.tap(find.text('Cancel order').last);
    await _settle(tester);
    expect(api.calls, contains('POST /admin/orders/$_sunita/cancel'));
    final body = _bodyOf(api, 'POST /admin/orders/$_sunita/cancel');
    expect(body['refund'], isTrue);
    expect(body['reason'], 'Customer not reachable');
    expect(api.admin.orders.firstWhere((o) => o['publicId'] == _sunita)['status'], 'cancelled');
    await _settle(tester);
    // The page stays scrolled to where the actions were: the timeline and payment show the cancel.
    expect(_t('Cancelled by the SarvaMed team'), findsOneWidget);
    expect(_t('Refund on its way'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('cash is taken from a rider after a confirm that shows the amount', (tester) async {
    _size(tester, const Size(393, 852));
    final api = _admin();
    await tester.pumpWidget(_app(api, const AdminHome()));
    await _settle(tester);
    await tester.tap(find.text('Riders'));
    await _settle(tester);
    expect(_t('Cash to hand over: ₹1,240.50'), findsOneWidget);
    await tester.ensureVisible(find.text('Cash received').first);
    await tester.pump();
    await tester.tap(find.text('Cash received').first);
    await _settle(tester, times: 4);
    expect(_t('Mark ₹1,240.50 received'), findsOneWidget);
    await tester.tap(_t('Mark ₹1,240.50 received'));
    await _settle(tester);
    expect(_bodyOf(api, 'POST /admin/partners/21/cash-handover')['amount'], 124050);
    expect(_t('Cash to hand over: ₹1,240.50'), findsNothing);
    await _done(tester);
  });

  testWidgets('a store is added', (tester) async {
    _size(tester, const Size(393, 852));
    final api = _admin();
    await tester.pumpWidget(_app(api, const AdminHome()));
    await _settle(tester);
    await tester.tap(find.text('Stores'));
    await _settle(tester);
    expect(_t('Jivan Pharmacy'), findsOneWidget);
    await tester.tap(find.text('Add store').first);
    await _settle(tester, times: 4);
    final fields = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), 'New Care Pharmacy');
    await tester.enterText(fields.at(1), '9000000001');
    await tester.enterText(fields.at(7), '364005, 364006'); // after name, mobile, email, address, area, city, store pincode
    await tester.pump();
    await tester.tap(find.text('Add store').last);
    await _settle(tester);
    expect(api.calls, contains('POST /admin/stores'));
    expect(_bodyOf(api, 'POST /admin/stores')['pincodes'], ['364005', '364006']);
    expect(api.admin.stores.any((s) => s['name'] == 'New Care Pharmacy'), isTrue);
    await _done(tester);
  });

  testWidgets('on the website the order opens beside the list', (tester) async {
    _size(tester, const Size(1280, 800));
    final api = _admin();
    await tester.pumpWidget(_app(api, const AdminHome()));
    await _settle(tester);
    expect(find.text('Sign out'), findsOneWidget); // in the side menu
    await tester.tap(find.text('Orders'));
    await _settle(tester);
    expect(_t('Choose an order'), findsOneWidget);
    await tester.tap(_t('Ravi Shah'));
    await _settle(tester);
    expect(_t('Move to another store'), findsOneWidget); // a new order can move
    expect(_t('Ravi Shah'), findsWidgets); // in the list and the open order
    expect(api.calls, contains('GET /admin/orders/b7d2e4f1-0002-4c1a-9a51-000000000002'));
    await _done(tester);
  });

  group('several pharmacists per store (switched off)', () {
    testWidgets('the store settings show no pharmacist on duty while off', (tester) async {
      _size(tester, const Size(393, 852));
      await tester.pumpWidget(_app(FakePartnerApi(clock: () => _now), const StoreSettingsScreen()));
      await _settle(tester);
      expect(_t('Shree Medical Store'), findsOneWidget);
      expect(_t('PHARMACIST ON DUTY'), findsNothing);
      await _done(tester);
    });

    testWidgets('switched on, the pharmacist on duty is kept apart from the store', (tester) async {
      _size(tester, const Size(393, 852));
      final store = InMemoryStore();
      await store.setString('pharmacist_name', 'R. Mehta');
      await store.setString('pharmacist_reg_no', 'GJ-12345');
      await tester.pumpWidget(_app(
        FakePartnerApi(clock: () => _now),
        const StoreSettingsScreen(),
        more: [
          keyValueStoreProvider.overrideWithValue(store),
          partnerConfigProvider.overrideWithValue(const PartnerConfig(pharmacyStaff: true)),
        ],
      ));
      await _settle(tester);
      await tester.scrollUntilVisible(_t('PHARMACIST ON DUTY'), 200, scrollable: find.byType(Scrollable).first);
      expect(_t('R. Mehta · Reg. GJ-12345'), findsOneWidget);
      final container = ProviderScope.containerOf(tester.element(find.byType(StoreSettingsScreen)));
      final session = container.read(storeSessionProvider);
      expect(session.staff, const StaffMember(name: 'R. Mehta', regNo: 'GJ-12345'));
      expect(session.storeId, 1);
      expect(session.storeName, 'Shree Medical Store');
      await Scrollable.ensureVisible(tester.element(find.text('Clear')), alignment: 0.5);
      await tester.pump();
      await tester.tap(find.text('Clear'));
      await _settle(tester, times: 2);
      expect(store.getString('pharmacist_name'), '');
      expect(_t('Nobody yet'), findsOneWidget);
      await _done(tester);
    });
  });
}
