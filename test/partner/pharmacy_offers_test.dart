import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/order_alert.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/order_screen.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_data.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';
import 'package:sarvamed/partner/push.dart';

/// Rider offers seen from the store (a rider declines, or has yet to
/// accept), the new-order alert, and the counter PC's two panes.
final _now = DateTime.utc(2026, 12, 23, 10, 0);

const _declined = 'd5f9b3c7-0010-4c1a-9a51-000000000010'; // paid, Imran declined
const _paid = 'f6a4b2c8-0006-4c1a-9a51-000000000006';

class _Rings extends OrderAlert {
  final titles = <String>[];

  @override
  Future<void> ring({required String title, required String body, void Function()? onOpen}) async => titles.add(title);
}

Widget _app(FakePartnerApi api, Widget home, {OrderAlert? alert}) => ProviderScope(
      overrides: [
        partnerApiProvider.overrideWithValue(api),
        clockProvider.overrideWithValue(() => _now),
        if (alert != null) orderAlertProvider.overrideWithValue(alert),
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

Future<void> _size(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  group('StoreOrder offers', () {
    StoreOrder o(String status, {Map<String, dynamic>? partner, Map<String, dynamic>? decline}) => StoreOrder({
          'publicId': 'abcdef12-3456',
          'status': status,
          if (partner != null) 'partner': partner,
          if (decline != null) 'lastDecline': decline,
        });
    const decline = {'partnerName': 'Imran', 'reason': 'too_far', 'at': '2026-12-23T09:57:00Z'};

    test('a decline with nobody new needs another rider', () {
      final d = o('paid', decline: decline);
      expect(d.riderDeclined, isTrue);
      expect(d.lastDecline!.partnerName, 'Imran');
      expect(d.lastDecline!.at, DateTime.utc(2026, 12, 23, 9, 57));
      expect(declineReasonLabel(d.lastDecline!.reason), 'Too far');
    });

    test('a new offer after a decline waits for the rider', () {
      final d = o('packed', partner: {'id': 22, 'name': 'Deepak', 'assignmentStatus': 'offered'}, decline: decline);
      expect(d.riderDeclined, isFalse);
      expect(d.waitingForRider, isTrue);
    });

    test('a declined offer still on the order, or a finished order', () {
      expect(o('paid', partner: {'id': 22, 'assignmentStatus': 'declined'}, decline: decline).riderDeclined, isTrue);
      expect(o('delivered', decline: decline).riderDeclined, isFalse);
    });

    test('older servers: no assignmentStatus means accepted', () {
      final d = o('packed', partner: {'id': 21, 'name': 'Suresh'});
      expect(d.waitingForRider, isFalse);
      expect(d.riderDeclined, isFalse);
    });

    test('decline events by name, event or type', () {
      expect(isDeclineEvent('partner_declined', const {}), isTrue);
      expect(isDeclineEvent('order', const {'event': 'partner_declined'}), isTrue);
      expect(isDeclineEvent('notification', const {'type': 'partner_declined'}), isTrue);
      expect(isDeclineEvent('order', const {'event': 'paid'}), isFalse);
    });
  });

  testWidgets('a declined order says so, and a new rider gets an offer to accept', (tester) async {
    await _size(tester, const Size(393, 852));
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const StoreOrderScreen(orderId: _declined)));
    await _settle(tester);
    expect(_t('Rider declined — assign another'), findsOneWidget);
    expect(_t('Imran Shaikh declined: Too far'), findsOneWidget);
    await tester.tap(_t('Assign another rider'));
    await _settle(tester);
    await tester.tap(_t('Deepak Patel'));
    await _settle(tester);
    expect(api.calls, contains('POST /medical/orders/$_declined/assign-partner'));
    expect(_t('Rider declined — assign another'), findsNothing);
    expect(_t('Waiting for Deepak Patel to accept'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('the queue marks declined orders and orders waiting for a rider', (tester) async {
    await _size(tester, const Size(393, 852));
    final api = FakePartnerApi(clock: () => _now);
    await tester.runAsync(() => api.send('POST', '/medical/orders/$_paid/assign-partner', body: {'partnerId': 22}));
    await tester.pumpWidget(_app(api, const PharmacyHome(initialTab: QueueTab.toPack)));
    await _settle(tester);
    expect(_t('Sunita Verma'), findsOneWidget);
    expect(_t('Rider declined — assign another'), findsOneWidget);
    expect(_t('Waiting for rider to accept'), findsOneWidget);
    await _done(tester);
  });

  testWidgets('a new prescription rings once; the first load does not', (tester) async {
    await _size(tester, const Size(393, 852));
    final api = FakePartnerApi(clock: () => _now);
    final rings = _Rings();
    await tester.pumpWidget(_app(api, const PharmacyHome(), alert: rings));
    await _settle(tester);
    expect(rings.titles, isEmpty);
    api.addNewPrescription(patient: 'Lata Iyer');
    final container = ProviderScope.containerOf(tester.element(find.byType(PharmacyHome)));
    container.invalidate(storeQueueProvider);
    await _settle(tester);
    expect(rings.titles, ['New prescription']);
    expect(_t('Lata Iyer'), findsOneWidget);
    container.invalidate(storeQueueProvider);
    await _settle(tester);
    expect(rings.titles, hasLength(1));
    await _done(tester);
  });

  testWidgets('a tapped notification opens its order', (tester) async {
    await _size(tester, const Size(393, 852));
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const PharmacyHome()));
    await _settle(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(PharmacyHome)));
    container.read(pushOpenedOrderProvider.notifier).state = _declined;
    await _settle(tester);
    expect(find.byType(StoreOrderScreen), findsOneWidget);
    expect(_t('Imran Shaikh declined'), findsOneWidget);
    expect(container.read(pushOpenedOrderProvider), isNull);
    await _done(tester);
  });

  testWidgets('on a wide screen the order opens beside the queue', (tester) async {
    await _size(tester, const Size(1280, 800));
    final api = FakePartnerApi(clock: () => _now);
    await tester.pumpWidget(_app(api, const PharmacyHome()));
    await _settle(tester);
    expect(_t('Choose an order'), findsOneWidget);
    await tester.tap(_t('Asha Patel'));
    await _settle(tester);
    expect(_t('Choose an order'), findsNothing);
    expect(find.byType(StoreOrderScreen), findsOneWidget);
    expect(_t('Verify prescription'), findsOneWidget);
    expect(_t('Orders'), findsWidgets); // the queue is still there
    await tester.tap(find.byTooltip('Close'));
    await _settle(tester, times: 2);
    expect(_t('Choose an order'), findsOneWidget);
    await _done(tester);
  });
}
