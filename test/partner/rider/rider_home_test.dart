import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/partner/rider/rider_api.dart';
import 'package:sarvamed/partner/live_events.dart';
import 'package:sarvamed/partner/rider/rider_location.dart';
import 'package:sarvamed/partner/rider/rider_ui.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';

import '../../helpers.dart';
import 'rider_test_support.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('home lists my deliveries, today’s totals and never a medicine name', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);

    expect(txt('Off duty'), findsWidgets);
    expect(txt('On the way'), findsOneWidget);
    expect(txt('Ready for pickup'), findsOneWidget);
    expect(txt('Collect ₹155.50'), findsOneWidget);
    expect(txt('Paid online'), findsOneWidget);
    expect(txt('Shree Medical Store'), findsWidgets);
    // Two of the sample deliveries were today; ₹210 was cash.
    expect(txt('₹210'), findsWidgets);
    expect(txt('Paracetamol'), findsNothing);
    expect(txt('New delivery'), findsNothing, reason: 'no offer in this sample');
    await finish(tester);
  });

  testWidgets('position is sent while available or carrying a delivery, never otherwise', (tester) async {
    phone(tester);
    // Nothing to carry: off duty sends nothing.
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false, withJobs: false);
    final gps = FakeRiderLocation();
    await tester.pumpWidget(riderApp(const RiderHome(), api, location: gps));
    await settle(tester);
    expect(txt('You’re off duty'), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester, 2);
    expect(api.sentLocations, isEmpty, reason: 'nothing is sent while off duty');

    await tester.tap(txt('Off duty').first);
    await settle(tester);
    expect(api.online, isTrue);
    expect(gps.watching, 1);
    expect(api.sentLocations, isNotEmpty, reason: 'available riders share where they are, for offers');
    final before = api.sentLocations.length;
    await tester.pump(const Duration(seconds: 2));
    await settle(tester, 2);
    expect(api.sentLocations.length, greaterThan(before), reason: 'sent again on the interval');

    // Off duty again (after the first toast has gone): sending stops.
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(txt('Available').first);
    await settle(tester);
    expect(api.online, isFalse);
    final stopped = api.sentLocations.length;
    await tester.pump(const Duration(seconds: 3));
    await settle(tester, 2);
    expect(api.sentLocations.length, stopped);
    await finish(tester);
  });

  testWidgets('an accepted delivery keeps sharing even off duty', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);
    expect(api.online, isFalse);
    expect(api.sentLocations, isNotEmpty);
    await finish(tester);
  });

  testWidgets('location refused: a banner opens Settings', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    final gps = FakeRiderLocation(access: RiderLocationAccess.denied);
    await tester.pumpWidget(riderApp(const RiderHome(), api, location: gps));
    await settle(tester);
    expect(txt('can’t see your location'), findsOneWidget);
    await tester.tap(txt('Open settings'));
    await settle(tester, 2);
    expect(gps.settingsOpened, [RiderLocationAccess.denied]);
    expect(api.sentLocations, isEmpty);

    // Allowed in Settings, back in the app: sharing starts.
    gps.access = RiderLocationAccess.granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(txt('can’t see your location'), findsNothing);
    expect(api.sentLocations, isNotEmpty);
    await finish(tester);
  });

  testWidgets('a new offer shows with a countdown and can be accepted', (tester) async {
    phone(tester);
    final clock = TestClock();
    final api = RiderSampleApi(clock: clock.call);
    await tester.pumpWidget(riderApp(const RiderHome(), api, clock: clock.call));
    await settle(tester);
    expect(txt('New delivery'), findsOneWidget);
    expect(txt('1:30'), findsOneWidget);
    expect(txt('Collect ₹240'), findsOneWidget);
    clock.advance(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(txt('1:20'), findsOneWidget);

    await tester.tap(txt('Accept'));
    await settle(tester);
    expect(api.calls, contains('POST /partner/orders/a93cd410-7e21-4b8f-8d55-1a2b3c4d5e6f/accept'));
    expect(txt('New delivery'), findsNothing);
    expect(find.byKey(const ValueKey('job-a93cd410-7e21-4b8f-8d55-1a2b3c4d5e6f')), findsOneWidget, reason: 'now one of my deliveries');
    expect(txt('Ready for pickup'), findsWidgets);
    await finish(tester);
  });

  testWidgets('declining asks why and sends the reason', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);
    await tester.tap(txt('Decline'));
    await settle(tester);
    expect(txt('Decline this delivery?'), findsOneWidget);
    await tester.tap(txt('Something else'));
    await settle(tester, 2);
    await tester.enterText(find.byType(TextField).last, 'Tyre puncture');
    await settle(tester, 2);
    await tester.tap(txt('Decline delivery'));
    await settle(tester);
    expect(api.declined.single.$2, 'other');
    expect(api.declined.single.$3, 'Tyre puncture');
    expect(txt('New delivery'), findsNothing);
    await finish(tester);
  });

  testWidgets('an offer that runs out disappears with a note', (tester) async {
    phone(tester);
    final clock = TestClock();
    final api = RiderSampleApi(clock: clock.call);
    await tester.pumpWidget(riderApp(const RiderHome(), api, clock: clock.call));
    await settle(tester);
    expect(txt('New delivery'), findsOneWidget);
    clock.advance(const Duration(seconds: RiderSampleApi.offerSeconds + 1));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(txt('New delivery'), findsNothing);
    expect(txt('ran out of time'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a live event reloads the list', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    final events = eventsController();
    addTearDown(events.close);
    await tester.pumpWidget(riderApp(const RiderHome(), api, events: events.stream));
    await settle(tester);
    final before = api.calls.where((c) => c == 'GET /partner/orders').length;
    events.add(const PartnerEvent('order', {'orderId': 'x', 'event': 'offered'}));
    await settle(tester);
    expect(api.calls.where((c) => c == 'GET /partner/orders').length, greaterThan(before));
    await finish(tester);
  });

  testWidgets('first time available on Android: the battery tip, once', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    final store = InMemoryStore();
    await tester.pumpWidget(riderApp(const RiderHome(), api, store: store));
    await settle(tester);
    await tester.tap(txt('Off duty').first);
    await settle(tester);
    expect(txt('Keep deliveries coming'), findsOneWidget);
    await tester.tap(txt('Got it'));
    await settle(tester);
    expect(txt('Keep deliveries coming'), findsNothing);
    expect(store.getString(kRiderBatteryTipKey), isNotNull);
    await finish(tester);
  });

  testWidgets('picked up needs the seal code on the bag', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);

    await tester.tap(txt('Ready for pickup'));
    await settle(tester);
    expect(txt('Collect the sealed bag'), findsOneWidget);
    expect(txt('Start navigation'), findsWidgets);
    expect(txt('Call store'), findsOneWidget);
    // No seal code on screen or from the server: the rider reads it off the bag.
    expect(txt('SM-3HD8R'), findsNothing);
    expect(api.views.any((v) => v.containsKey('sealCode')), isFalse);

    await tester.tap(txt('Picked up'));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('rider-code')), 'SM-WRONG');
    await settle(tester, 2);
    await tester.tap(txt('Confirm pickup'));
    await settle(tester);
    expect(txt('doesn’t match the bag'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('rider-code')), 'sm-3hd8r');
    await settle(tester, 2);
    expect(api.pickupCodes.last, 'SM-WRONG', reason: 'what the rider typed is sent');
    await settle(tester, 2);
    await tester.tap(txt('Confirm pickup'));
    await settle(tester);
    expect(txt('On the way'), findsWidgets);
    expect(txt('Delivered'), findsWidgets);
    await finish(tester);
  });

  testWidgets('delivered needs the customer’s code and, for cash, the cash', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);

    await tester.tap(txt('On the way'));
    await settle(tester);
    expect(txt('Cash to collect'), findsOneWidget);
    expect(txt('98XXXXX210'), findsOneWidget);

    await tester.tap(txt('Delivered').last);
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('rider-code')), '1111');
    await settle(tester, 2);
    // Not until the cash is ticked.
    await tester.tap(txt('Mark delivered'), warnIfMissed: false);
    await settle(tester, 2);
    expect(api.calls.where((c) => c.endsWith('/deliver')), isEmpty);

    await tester.tap(txt('I collected ₹155.50 in cash'));
    await settle(tester, 2);
    await tester.tap(txt('Mark delivered'));
    await settle(tester);
    expect(txt('isn’t right'), findsOneWidget);

    // Took a little less: that is recorded.
    await tester.enterText(find.byKey(const ValueKey('rider-code')), SampleCodes.delivery);
    await tester.tap(txt('Took a different amount?'));
    await settle(tester, 2);
    await tester.enterText(find.byType(TextField).last, '150');
    await settle(tester, 2);
    await tester.tap(txt('Mark delivered'));
    await settle(tester, 10);
    expect(txt('YOUR DELIVERIES'), findsOneWidget, reason: 'back on the list');
    expect(txt('Cash to collect'), findsNothing);

    // The Today tab lists it, short by what was not taken.
    await tester.pumpWidget(riderApp(const RiderToday(), api));
    await settle(tester);
    expect(txt('Short by ₹5.50'), findsOneWidget);
    expect(txt('With you'), findsWidgets);
    expect(txt('Cash to hand over'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('today: totals, today’s deliveries, and the history by day', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await tester.pumpWidget(riderApp(const RiderToday(), api));
    await settle(tester);
    expect(txt('Delivered today'), findsOneWidget);
    expect(txt('Cash to hand over'), findsOneWidget);
    // Two of the sample's deliveries were today, one yesterday.
    expect(txt('Kaliyabid'), findsOneWidget);
    expect(txt('Ghogha Circle'), findsOneWidget);
    expect(txt('Sardarnagar'), findsNothing, reason: 'yesterday is in the history');
    expect(txt('Paracetamol'), findsNothing);

    await tester.tap(txt('All past deliveries'));
    await settle(tester);
    expect(find.byType(RiderHistoryScreen), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('YESTERDAY'), findsOneWidget);
    expect(txt('Sardarnagar'), findsOneWidget);
    // Yesterday ₹95 was taken for ₹90 due, and handed over.
    expect(txt('Extra ₹5'), findsOneWidget);
    expect(txt('Handed over'), findsWidgets);
    await finish(tester);
  });

  test('pickup before accepting is refused, and no seal code ever reaches the rider', () async {
    final api = RiderApi(RiderSampleApi(clock: () => riderTestNow));
    final jobs = await api.activeJobs();
    expect(jobs.first.isOffer, isTrue, reason: 'offers come first');
    expect(jobs.first.offerExpiresAt, isNotNull);
    await expectLater(
      api.pickUp(jobs.first.id, 'SM-9PL4X'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'offer_not_accepted')),
    );
    expect(riderErrorText(const ApiException('offer_not_accepted')), 'Accept this delivery first.');
  });

  testWidgets('no internet on delivery: kept with its code, sent once back online with the same key', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);
    await tester.tap(txt('On the way'));
    await settle(tester);
    await tester.tap(txt('Delivered').last);
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('rider-code')), SampleCodes.delivery);
    await tester.tap(txt('I collected ₹155.50 in cash'));
    await settle(tester, 2);
    api.offline = true;
    await tester.tap(txt('Mark delivered'));
    await settle(tester);
    expect(txt('Will send when you’re back online'), findsWidgets);
    expect(txt('YOUR DELIVERIES'), findsOneWidget, reason: 'back on the list');
    expect(txt('You’re offline'), findsWidgets);
    expect(txt('Not sent yet'), findsOneWidget);
    expect(api.calls.where((c) => c.endsWith('/deliver')), isEmpty);

    api.offline = false;
    await tester.pump(const Duration(seconds: 2));
    await settle(tester, 10);
    final delivers = api.idempotencyKeys.where((k) => k.contains('/deliver')).toList();
    expect(delivers, hasLength(1), reason: 'sent once, by the outbox');
    expect(txt('You’re offline'), findsNothing);
    expect(txt('Not sent yet'), findsNothing);
    await finish(tester);
  });
}

/// The sample's codes.
class SampleCodes {
  static const delivery = RiderSampleApi.deliveryCode;
}
