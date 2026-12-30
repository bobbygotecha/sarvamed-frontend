import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/api_client.dart' show fakeError;
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/admin/admin_data.dart';
import 'package:sarvamed/partner/admin/admin_order_screen.dart';
import 'package:sarvamed/partner/order_alert.dart';
import 'package:sarvamed/partner/partner_help.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/partner_version.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/order_screen.dart';
import 'package:sarvamed/partner/pharmacy/packing_slip.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_data.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';
import 'package:sarvamed/partner/pharmacy/quote_editor.dart';
import 'package:sarvamed/partner/pharmacy/slip_pdf.dart';
import 'package:sarvamed/partner/pharmacy/store_settings_screen.dart';
import 'package:sarvamed/partner/push.dart';

/// The pharmacy pilot features on the sample server: unavailable reasons
/// and substitutes in the quote, the packing slip, today's numbers, the
/// busy pause, the alert settings, failed deliveries and proofs, masked
/// calls, the version check and "Contact SarvaMed".
final _now = DateTime.utc(2026, 12, 23, 10, 0);

const _verified = 'c3e9a7b4-0003-4c1a-9a51-000000000003';
const _packed = 'a9c5e1d7-0007-4c1a-9a51-000000000007';
const _failed = 'e8c2a4f6-0012-4c1a-9a51-000000000012';
const _proof = 'f3b7d1e9-0013-4c1a-9a51-000000000013';

class _Rings extends OrderAlert {
  final titles = <String>[];

  @override
  Future<void> ring({required String title, required String body, void Function()? onOpen}) async => titles.add(title);
}

class _Push implements PartnerPush {
  final messagesCtl = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Future<String?> token() async => null;
  @override
  Future<void> createChannels() async {}
  @override
  Future<void> deleteToken() async {}
  @override
  Stream<String> get tokenRefreshed => const Stream.empty();
  @override
  Stream<Map<String, dynamic>> get messages => messagesCtl.stream;
  @override
  Stream<String> get opened => const Stream.empty();
}

/// The sample server without one route (an older server).
class _Without extends FakePartnerApi {
  _Without(this.route) : super(clock: () => _now);
  final String route;

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) {
    if (path == route) throw fakeError(404, 'not_found', 'Route not found');
    return super.send(method, path, query: query, body: body);
  }
}

Widget _app(FakePartnerApi api, Widget home, {KeyValueStore? store, List<Override> more = const []}) => ProviderScope(
      overrides: [
        partnerApiProvider.overrideWithValue(api),
        clockProvider.overrideWithValue(() => _now),
        if (store != null) keyValueStoreProvider.overrideWithValue(store),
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

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

Map<String, dynamic> _body(FakePartnerApi api, String call) => api.bodies[api.calls.lastIndexOf(call)];

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  // Mid-screen, clear of the header and the bottom bar.
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await tester.pump();
  await tester.tap(f);
}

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
  group('data', () {
    test('an unavailable line says why; a substitute points at its original', () {
      final pan = QuoteLine(name: 'Pan 40', medicineId: 3, qty: 15, price: '155.00')
        ..available = false
        ..unavailableReason = 'out_of_stock';
      final sub = QuoteLine(name: 'Pantoprazole 40', medicineId: 37, qty: 15, price: '45.00', substituteOf: pan);
      final other = QuoteLine(name: 'Syrup', available: false, unavailableReason: 'other', unavailableNote: ' Not made any more ');
      final items = quoteItemsJson([pan, sub, other]);
      expect(items[0], {'medicineName': 'Pan 40', 'medicineId': 3, 'qty': 15, 'status': 'unavailable', 'unavailable': true, 'unavailableReason': 'out_of_stock'});
      expect(items[1]['substituteFor'], 0);
      expect(items[1]['price'], '45.00');
      expect(items[2]['unavailableNote'], 'Not made any more');
      expect(quoteTotalPaise([pan, sub, other], ''), 15 * 4500);
      expect(unavailableReasonLabel('needs_new_prescription'), 'Needs a new prescription');
    });

    test('delivery failures and proofs are read from the order', () {
      final failed = StoreOrder({
        'status': 'delivery_failed',
        'events': [
          {'event': 'partner_accepted'},
          {'event': 'delivery_failed', 'at': '2026-12-23T09:54:00Z', 'data': {'reason': 'address_not_found', 'note': 'No such flat'}},
        ],
      });
      expect(failed.deliveryFailed, isTrue);
      expect(failed.tab, QueueTab.outForDelivery);
      expect(failed.deliveryFailure!.reason, 'address_not_found');
      expect(failed.deliveryFailure!.note, 'No such flat');
      expect(deliveryReasonLabel('address_not_found'), 'Address not found');
      expect(statusLabel('delivery_failed'), 'Delivery failed');
      expect(StoreOrder({'status': 'delivery_failed', 'deliveryFailure': {'reason': 'no_cash'}}).deliveryFailure!.reason, 'no_cash');

      final proof = StoreOrder({
        'status': 'out_for_delivery',
        'proofPending': true,
        'proof': {
          'photos': ['https://x/1.jpg', {'url': 'https://x/2.jpg'}],
          'reason': 'left_at_door',
          'note': 'Blue door',
          'at': '2026-12-23T09:56:00Z',
        },
      });
      expect(proof.needsStore, isTrue);
      expect(proof.proof!.photos, ['https://x/1.jpg', 'https://x/2.jpg']);
      expect(proof.proof!.note, 'Blue door');
      expect(StoreOrder(const {'status': 'packed'}).proof, isNull);
    });

    test('a push names its order for every event', () {
      expect(pushOrderId({'event': 'proof_submitted', 'orderId': 'abc'}), 'abc');
      expect(pushOrderId({'event': 'delivery_failed', 'order_id': 'def'}), 'def');
      expect(pushOrderId({'type': 'delivery_failed', 'deeplink': 'sarvamed://medical/orders/ghi?x=1'}), 'ghi');
      expect(pushOrderId({'event': 'other'}), isNull);
      expect(storeEventName('message', {'event': 'proof_submitted'}), 'proof_submitted');
      expect(storeEventName('delivery_failed', const {}), 'delivery_failed');
    });

    test('versions compare part by part', () {
      expect(compareVersions('1.2.10', '1.2.9'), greaterThan(0));
      expect(compareVersions('1.2', '1.2.0'), 0);
      expect(compareVersions('1.0.0+5', '1.0.1'), lessThan(0));
      const info = AppVersionInfo(latest: '1.4.0', minimum: '1.2.0', forceUpdate: false);
      expect(info.mustUpdate('1.1.9'), isTrue);
      expect(info.mustUpdate('1.2.0'), isFalse);
      expect(info.canUpdate('1.3.0'), isTrue);
      expect(info.canUpdate('1.4.0'), isFalse);
      expect(const AppVersionInfo(latest: '1.0.0', minimum: '', forceUpdate: true).mustUpdate('9.9.9'), isTrue);
    });

    test('alert settings are kept on the device', () async {
      final store = InMemoryStore();
      expect(AlertSettings.read(store).tone, 'order');
      expect(AlertSettings.read(store).vibrate, isTrue);
      expect(AlertSettings.read(store).repeat, isFalse);
      await const AlertSettings(tone: 'chime', vibrate: false, repeat: true).save(store);
      final s = AlertSettings.read(store);
      expect((s.tone, s.vibrate, s.repeat), ('chime', false, true));
      expect(s.asset, 'sounds/partner_chime.wav');
      final c = ProviderContainer(overrides: [keyValueStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      expect(c.read(orderAlertProvider).settings.tone, 'chime');
      await c.read(alertSettingsProvider.notifier).set(s.copyWith(tone: 'beep'));
      expect(c.read(orderAlertProvider).settings.tone, 'beep');
      expect(store.getString('partner_alert_tone'), 'beep');
    });

    test('sample server: pause, stats, slip, proof and calls', () async {
      final api = FakePartnerApi(clock: () => _now);
      final repo = PharmacyRepo(api);
      await repo.pause(30);
      expect(storePausedUntil(await repo.store(), _now), _now.add(const Duration(minutes: 30)));
      await repo.resume();
      expect(storePausedUntil(await repo.store(), _now), isNull);
      final stats = await repo.statsToday();
      expect(stats.delivered, 1);
      expect(stats.revenue, 11850);
      final slip = await repo.slip(_failed);
      expect(slip.sealCode, 'SM-4D8P1');
      expect(slip.amountToCollect, 11850);
      expect(slip.items.map((i) => i.quantity), [10, 3]);
      final subs = await repo.substitutes(1);
      expect(subs.map((s) => s.name), ['Paracetamol 650', 'Crocin 650', 'Calpol 650']);
      expect(subs.first.price, '1.10');
      expect(await repo.substitutes(99), isEmpty);
      expect(Substitute({'price': '9', 'pricePaise': 1250}).price, '12.50');
      expect(callErrorText(const ApiException('phone_missing', status: 409)), contains('no phone number'));
      expect((await repo.call(_packed, 'rider')).bridge, isTrue);
      expect((await repo.call(_packed, 'customer')).mode, 'callback');
      api.callingConfigured = false;
      await expectLater(repo.call(_packed, 'customer'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)));
    });
  });

  test('admin: a failed delivery reads, a proof is approved', () async {
    final api = FakePartnerApi(role: 'admin', clock: () => _now);
    final repo = AdminRepo(api);
    expect((await repo.order(_failed)).deliveryFailure!.reason, 'customer_not_reachable');
    expect((await repo.order(_proof)).proofPending, isTrue);
    await expectLater(repo.rejectProof(_proof, ' '), throwsA(isA<ApiException>()));
    await repo.approveProof(_proof);
    expect((await repo.order(_proof)).status, 'delivered');
    expect(api.calls, contains('POST /admin/orders/$_proof/proof/approve'));
    await expectLater(repo.approveProof(_proof), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'no_proof_pending')));
    await repo.reattempt(_failed);
    expect((await repo.order(_failed)).status, 'out_for_delivery');
  });

  testWidgets('admin: the order shows the proof, approved after a confirm', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(role: 'admin', clock: () => _now);
    await tester.pumpWidget(_app(api, const AdminOrderScreen(orderId: _proof)));
    await _settle(tester);
    expect(_t('The rider sent a proof of delivery'), findsOneWidget);
    expect(_t('Given to a neighbour'), findsOneWidget);
    await tester.tap(find.text('Approve delivery'));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Approve'));
    await _settle(tester);
    expect(api.calls, contains('POST /admin/orders/$_proof/proof/approve'));
    await _done(tester);
  });

  testWidgets('admin: a failed delivery says why', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(role: 'admin', clock: () => _now);
    await tester.pumpWidget(_app(api, const AdminOrderScreen(orderId: _failed)));
    await _settle(tester);
    expect(_t('Delivery failed'), findsWidgets);
    expect(_t('Customer not reachable'), findsOneWidget);
    await _done(tester);
  });

  test('the packing slip PDF builds for each paper', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final slip = PackingSlip({
      'orderNo': 'A9C5E1D7',
      'createdAt': '2026-12-23T08:50:00Z',
      'customerFirstName': 'Vikram',
      'area': 'Kaliyabid',
      'pincode': '364002',
      'items': [
        {'name': 'Dolo 650', 'strength': '650mg', 'quantity': 10},
      ],
      'sealCode': 'SM-7K2Q9',
      'paymentMethod': 'cash',
      'amountToCollect': 11850,
    });
    for (final p in SlipPaper.values) {
      final bytes = await packingSlipPdf(slip, p, store: 'Shree Medical Store');
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });

  testWidgets('a line marked not available asks why, and a substitute is offered from the catalogue', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const _QuoteFor(_verified)));
    await _settle(tester);
    expect(_t('Pan 40'), findsOneWidget);
    expect(find.byType(QtyStepper), findsNWidgets(2));

    // Not available: a reason is needed.
    await tester.tap(find.text('Not available').first);
    await _settle(tester, times: 4);
    for (final r in ['Out of stock', 'Discontinued', 'Needs a new prescription', 'Other']) {
      expect(_t(r), findsWidgets);
    }
    await tester.tap(find.text('Mark not available'));
    await _settle(tester, times: 2);
    expect(_t('Choose a reason.'), findsOneWidget);
    await tester.tap(_t('Out of stock'));
    await tester.pump();
    await tester.tap(find.text('Mark not available'));
    await _settle(tester, times: 4);
    expect(_t('Not available: Out of stock'), findsOneWidget);

    // A substitute, cheapest first.
    await tester.tap(find.text('Offer a substitute').first);
    await _settle(tester, times: 6);
    expect(api.calls, contains('GET /medical/catalogue/3/substitutes'));
    expect(find.text('Cheapest'), findsOneWidget);
    final cheap = tester.getTopLeft(find.text('Pantoprazole 40'));
    final dear = tester.getTopLeft(find.text('Pantocid 40'));
    expect(cheap.dy, lessThan(dear.dy));
    await tester.tap(find.text('Pantoprazole 40'));
    await _settle(tester, times: 4);
    expect(_t('Substitute for Pan 40'), findsOneWidget);

    // The vitamin syrup was read by name only: give it a price.
    await tester.enterText(find.byType(EditableText).at(1), '60');
    await tester.pump();
    await tester.tap(_t('Send to customer'));
    await _settle(tester);
    final items = _body(api, 'POST /medical/orders/$_verified/quote')['items'] as List;
    expect(items[0], containsPair('unavailableReason', 'out_of_stock'));
    expect(items[0], containsPair('unavailable', true));
    expect(items[1], containsPair('medicineName', 'Pantoprazole 40'));
    expect(items[1], containsPair('substituteFor', 0));
    expect(items[1], containsPair('qty', 15));
    await _done(tester);
  });

  testWidgets('the quantity stepper changes the line and the total', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const _QuoteFor(_verified)));
    await _settle(tester);
    expect(_t('₹2325.00'), findsWidgets); // 15 × 155.00
    await tester.tap(find.byTooltip('More').first);
    await tester.pump();
    expect(_t('₹2480.00'), findsWidgets); // 16 × 155.00
    await tester.tap(find.byTooltip('Less').first);
    await tester.tap(find.byTooltip('Less').first);
    await tester.pump();
    expect(_t('₹2170.00'), findsWidgets); // 14 × 155.00
    await _done(tester);
  });

  testWidgets('a packed order has its packing slip, sized for a thermal roll', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _packed)));
    await _settle(tester);
    await _tapVisible(tester, find.text('Packing slip'));
    await _settle(tester);
    expect(find.byType(PackingSlipScreen), findsOneWidget);
    expect(api.calls, contains('GET /medical/orders/$_packed/slip'));
    expect(find.text('SM-7K2Q9'), findsOneWidget);
    expect(_t('Vikram'), findsOneWidget);
    expect(_t('Paid: nothing to collect'), findsOneWidget);
    expect(_t('Share or print'), findsOneWidget);
    final wide = tester.getSize(find.byType(SlipPreview)).width;
    await tester.tap(find.text('58 mm'));
    await tester.pump();
    expect(tester.getSize(find.byType(SlipPreview)).width, lessThan(wide));
    await _done(tester);
  });

  testWidgets('the Store tab shows today, the pause, the alert and Contact SarvaMed', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    final store = InMemoryStore();
    await tester.pumpWidget(_app(api, const StoreSettingsScreen(inTab: true), store: store));
    await _settle(tester);
    expect(api.calls, contains('GET /medical/stats/today'));
    expect(_t('₹118.50'), findsOneWidget);
    expect(_t('Money from delivered orders'), findsOneWidget);
    expect(_t('4.2 min'), findsOneWidget);

    await _tapVisible(tester, find.text('Pause new orders'));
    await _settle(tester, times: 4);
    await tester.tap(_t('Pause for 15 min'));
    await _settle(tester);
    expect(_body(api, 'POST /medical/store/pause'), {'minutes': 15});
    expect(_t('New orders paused'), findsWidgets);

    await _tapVisible(tester, find.text('Chime'));
    await _settle(tester, times: 2);
    expect(store.getString('partner_alert_tone'), 'chime');
    await _tapVisible(tester, find.text('Ring until opened'));
    await tester.tap(find.byType(CupertinoSwitch).last);
    await _settle(tester, times: 2);
    expect(store.getString('partner_alert_repeat'), 'true');

    await _tapVisible(tester, find.text('Contact SarvaMed'));
    await _settle(tester);
    expect(api.calls, contains('GET /support'));
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(_t('8 am to 10 pm'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('today’s card hides on a server without the numbers', (tester) async {
    await _phone(tester);
    final api = _Without('/medical/stats/today');
    await tester.pumpWidget(_app(api, const StoreSettingsScreen(inTab: true)));
    await _settle(tester);
    expect(_t('Shree Medical Store'), findsOneWidget);
    expect(_t('Money from delivered orders'), findsNothing);
    await _done(tester);
  });

  testWidgets('new orders are paused from the Orders header, with a banner and Resume', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const PharmacyHome()));
    await _settle(tester);
    expect(_t('New orders paused'), findsNothing);
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await _settle(tester, times: 4);
    await tester.tap(_t('Pause for 30 min'));
    await _settle(tester);
    expect(_body(api, 'POST /medical/store/pause'), {'minutes': 30});
    expect(_t('30 min left'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await _settle(tester);
    expect(api.calls, contains('DELETE /medical/store/pause'));
    expect(_t('min left'), findsNothing);
    await _done(tester);
  });

  testWidgets('a failed delivery says why and goes out again', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _failed)));
    await _settle(tester);
    expect(_t('Delivery failed'), findsWidgets);
    expect(_t('Customer not reachable'), findsOneWidget);
    expect(_t('Called three times, no answer'), findsOneWidget);
    expect(_t('Cancel order'), findsOneWidget);
    await tester.tap(find.text('Try delivery again'));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Try again'));
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_failed/reattempt'));
    expect(_t('is delivering this order'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('a delivery proof is approved', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _proof)));
    await _settle(tester);
    expect(_t('Check the delivery proof'), findsOneWidget);
    expect(_t('Given to a neighbour'), findsOneWidget);
    expect(_t('Flat 12B'), findsOneWidget);
    await tester.tap(find.text('Approve delivery'));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Approve'));
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_proof/proof/approve'));
    expect(_t('Check the delivery proof'), findsNothing);
    await _done(tester);
  });

  testWidgets('a delivery proof is rejected with a note for the rider', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _proof)));
    await _settle(tester);
    await _tapVisible(tester, find.text('Reject proof'));
    await _settle(tester, times: 4);
    await tester.enterText(find.byType(EditableText).last, 'Hand it to the customer');
    await tester.pump();
    await tester.tap(find.text('Reject proof').last);
    await _settle(tester);
    expect(_body(api, 'POST /medical/orders/$_proof/proof/reject'), {'note': 'Hand it to the customer'});
    expect(_t('You rejected the rider’s proof'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('a proof that comes in rings like a new order', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    final rings = _Rings();
    final push = _Push();
    await tester.pumpWidget(_app(api, const PharmacyHome(), more: [
      orderAlertProvider.overrideWithValue(rings),
      partnerPushProvider.overrideWithValue(push),
    ]));
    await _settle(tester);
    expect(rings.titles, isEmpty); // the first load never rings
    push.messagesCtl.add({'event': 'proof_submitted', 'orderId': _packed});
    await _settle(tester);
    expect(rings.titles, ['Check the delivery proof']);
    await _done(tester);
  });

  testWidgets('calls go through SarvaMed; without calling set up the buttons fall back', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _packed)));
    await _settle(tester);
    await tester.tap(find.byTooltip('Call'));
    await _settle(tester, times: 4);
    expect(find.text('Call rider'), findsOneWidget);
    await tester.tap(find.text('Call customer'));
    await _settle(tester);
    expect(_body(api, 'POST /medical/orders/$_packed/call'), {'to': 'customer'});
    expect(_t('We’re calling you now'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    await tester.tap(find.byTooltip('Call'));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Call rider'));
    await _settle(tester);
    expect(_body(api, 'POST /medical/orders/$_packed/call'), {'to': 'rider'});
    await tester.pump(const Duration(seconds: 4));

    api.callingConfigured = false;
    await tester.tap(find.byTooltip('Call'));
    await _settle(tester, times: 4);
    await tester.tap(find.text('Call customer'));
    await _settle(tester);
    expect(_t('isn’t set up yet'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(StoreOrderScreen)));
    expect(container.read(maskedCallingOffProvider), isTrue);
    await tester.pump(const Duration(seconds: 4));
    // Now the header dials the customer's number directly, with no sheet.
    final calls = api.calls.length;
    await tester.tap(find.byTooltip('Call'));
    await _settle(tester, times: 2);
    expect(find.text('Call rider'), findsNothing);
    expect(api.calls.length, calls);
    await _done(tester);
  });

  testWidgets('too old a build gets only the update screen; an older one a banner', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now)
      ..appVersionInfo = {'latest': '2.0.0', 'minimum': '1.5.0', 'forceUpdate': false, 'updateUrl': 'https://example.com/app'};
    final store = InMemoryStore();
    Widget gate(String version) => _app(api, const PartnerVersionGate(child: Scaffold(body: Center(child: Text('The app')))),
        store: store, more: [partnerAppVersionProvider.overrideWithValue(version)]);
    await tester.pumpWidget(gate('1.0.0'));
    await _settle(tester);
    expect(api.calls, contains('GET /app/version'));
    expect(_t('Update SarvaMed'), findsOneWidget);
    expect(find.text('Update now'), findsOneWidget);
    expect(find.text('The app'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(gate('1.6.0'));
    await _settle(tester);
    expect(find.text('The app'), findsOneWidget);
    expect(_t('is ready'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(_t('is ready'), findsNothing);
    expect(store.getString('partner_update_dismissed'), '2.0.0');

    // Closed once: not shown again for the same version.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(gate('1.6.0'));
    await _settle(tester);
    expect(_t('is ready'), findsNothing);
    await _done(tester);
  });

  testWidgets('a server without /app/version says nothing', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now)..appVersionInfo = null;
    await tester.pumpWidget(_app(api, const PartnerVersionGate(child: Scaffold(body: Center(child: Text('The app'))))));
    await _settle(tester);
    expect(find.text('The app'), findsOneWidget);
    expect(_t('Update'), findsNothing);
    await _done(tester);
  });

  testWidgets('Contact SarvaMed leaves out what the server does not give', (tester) async {
    await _phone(tester);
    final api = FakePartnerApi(clock: () => _now)..support = {'phone': '+917940001234', 'email': '', 'hours': ''};
    await tester.pumpWidget(_app(
      api,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => Center(child: TextButton(onPressed: () => showPartnerHelp(context, ref), child: const Text('Help'))),
        ),
      ),
    ));
    await tester.tap(find.text('Help'));
    await _settle(tester);
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Email'), findsNothing);
    await _done(tester);
  });
}
