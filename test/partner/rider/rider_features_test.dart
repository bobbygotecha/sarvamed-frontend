import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/native/kit/kit.dart' show T;
import 'package:sarvamed/partner/rider/delivery_screen.dart';
import 'package:sarvamed/partner/rider/rider_api.dart';
import 'package:sarvamed/partner/rider/rider_earnings.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_links.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/rider_theme.dart';
import 'package:sarvamed/partner/rider/rider_ui.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';

import '../../helpers.dart';
import 'rider_test_support.dart';

const _onTheWay = 'b26aa809-4f89-41d3-9a0c-0305e82c3301';
const _toPickUp = 'c41be221-8a10-4c55-b0f2-6f3e91d2a7b4';

Future<RiderJob> _jobOf(WidgetTester tester, RiderSampleApi api, String id) async =>
    (await tester.runAsync(() => RiderApi(api).job(id)))!;

/// Opens one delivery's page on its own.
Future<void> _openDelivery(WidgetTester tester, RiderSampleApi api, String id, {FakeRiderLinks? links, FakeRiderCamera? camera, KeyValueStore? store}) async {
  final job = await _jobOf(tester, api, id);
  await tester.pumpWidget(riderApp(DeliveryScreen(job: job), api, links: links, camera: camera, store: store));
  await settle(tester);
}

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  // To the middle of the screen, clear of the glass header and the bottom bar.
  if (find.ancestor(of: f, matching: find.byType(Scrollable)).evaluate().isNotEmpty) {
    unawaited(Scrollable.ensureVisible(tester.element(f), alignment: 0.5));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f);
  await settle(tester);
}

/// A small Android phone with the text size at the rider screens' largest.
void _bigTextPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 690);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24);
  tester.view.viewPadding = const FakeViewPadding(top: 24);
  tester.platformDispatcher.textScaleFactorTestValue = kRiderMaxTextScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(loadAppFonts);

  group('navigation', () {
    test('links: Google navigation on Android, Google Maps then Apple Maps on iPhone, the address when there is no point', () {
      const point = RiderPlace(line: '12 Crescent Road', city: 'Bhavnagar', lat: 21.75, lng: 72.14);
      expect(navigationLinks(point, TargetPlatform.android).map((u) => '$u'), [
        'google.navigation:q=21.75,72.14',
        'https://www.google.com/maps/dir/?api=1&destination=21.75,72.14&travelmode=driving',
      ]);
      final ios = navigationLinks(point, TargetPlatform.iOS).map((u) => '$u').toList();
      expect(ios.first, 'comgooglemaps://?daddr=21.75,72.14&directionsmode=driving');
      expect(ios[1], startsWith('https://maps.apple.com/?daddr=21.75,72.14'));
      expect(ios.last, contains('google.com/maps/dir'));
      const text = RiderPlace(line: '4 Gandhi Nagar', city: 'Bhavnagar');
      expect('${navigationLinks(text, TargetPlatform.android).first}', 'google.navigation:q=4%20Gandhi%20Nagar%2C%20Bhavnagar');
      expect(navigationLinks(const RiderPlace(), TargetPlatform.android), isEmpty);
    });

    test('the next stop is the store before pickup and the customer after, with the server’s points', () async {
      final api = RiderApi(RiderSampleApi(clock: () => riderTestNow, withOffer: false));
      final toStore = await api.job(_toPickUp);
      expect((toStore.nextStop.lat, toStore.nextStop.lng), (21.7645, 72.1519));
      final toCustomer = await api.job(_onTheWay);
      expect((toCustomer.nextStop.lat, toCustomer.nextStop.lng), (21.7521, 72.1442), reason: 'the drop point wins over the address’s own');
    });

    testWidgets('Start navigation on the page opens turn-by-turn to the customer', (tester) async {
      phone(tester);
      final links = FakeRiderLinks();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _onTheWay, links: links);
      await _tapVisible(tester, find.text('Start navigation'));
      expect('${links.opened.single}', 'google.navigation:q=21.7521,72.1442');
      await finish(tester);
    });

    test('on iPhone without Google Maps it falls back to Apple Maps', () async {
      final links = FakeRiderLinks(missing: {'comgooglemaps'});
      const store = RiderPlace(line: '1 Test Road', lat: 21.7645, lng: 72.1519);
      expect(await startNavigation(links, store, platform: TargetPlatform.iOS), isTrue);
      expect(links.tried.first.scheme, 'comgooglemaps');
      expect(links.opened.single.host, 'maps.apple.com');
      expect('${links.opened.single}', contains('21.7645,72.1519'));
      // No Maps app at all: nothing opened, the screen says so.
      final none = FakeRiderLinks(missing: {'google.navigation', 'https'});
      expect(await startNavigation(none, store, platform: TargetPlatform.android), isFalse);
    });

    testWidgets('the delivery card on the home starts navigation too', (tester) async {
      phone(tester);
      final links = FakeRiderLinks();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const RiderHome(), api, links: links));
      await settle(tester);
      final card = find.byKey(const ValueKey('job-$_onTheWay'));
      await _tapVisible(tester, find.descendant(of: card, matching: find.text('Start navigation')));
      expect('${links.opened.single}', 'google.navigation:q=21.7521,72.1442');
      expect(find.byType(DeliveryScreen), findsNothing, reason: 'the button doesn’t open the delivery');
      await finish(tester);
    });
  });

  group('masked calls', () {
    testWidgets('Call customer dials the bridge number, never the customer’s own', (tester) async {
      phone(tester);
      final links = FakeRiderLinks();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false, callMode: 'bridge');
      await _openDelivery(tester, api, _onTheWay, links: links);
      await _tapVisible(tester, find.text('Call customer'));
      expect(api.callsAsked.single, (_onTheWay, 'customer'));
      expect('${links.opened.single}', 'tel:08040002222');
      await finish(tester);
    });

    testWidgets('a callback says SarvaMed is calling', (tester) async {
      phone(tester);
      final links = FakeRiderLinks();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false, callMode: 'callback');
      await _openDelivery(tester, api, _onTheWay, links: links);
      await _tapVisible(tester, find.text('Call store').first);
      expect(api.callsAsked.single, (_onTheWay, 'store'));
      expect(txt('We’re calling you now'), findsOneWidget);
      expect(links.opened, isEmpty);
      await finish(tester);
    });

    testWidgets('calling not set up: Call store dials the store, Call customer goes away', (tester) async {
      phone(tester);
      final links = FakeRiderLinks();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false, calling: false);
      await _openDelivery(tester, api, _toPickUp, links: links);
      expect(find.text('Call customer'), findsOneWidget);
      await _tapVisible(tester, find.text('Call store'));
      expect('${links.opened.single}', 'tel:9000000002');
      expect(find.text('Call customer'), findsNothing);
      await finish(tester);
    });
  });

  testWidgets('can’t deliver: a reason, a photo, then the rider is free', (tester) async {
    phone(tester);
    final camera = FakeRiderCamera();
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await tester.pumpWidget(riderApp(const RiderHome(), api, camera: camera));
    await settle(tester);
    await tester.tap(txt('On the way'));
    await settle(tester);
    await tester.tap(find.text('Can’t deliver'));
    await settle(tester);
    expect(txt('Customer not home'), findsOneWidget);
    expect(txt('Can’t reach the customer'), findsOneWidget);
    // Nothing chosen yet: nothing is sent.
    await tester.tap(find.text('Confirm, can’t deliver'), warnIfMissed: false);
    await settle(tester, 2);
    expect(api.failures, isEmpty);

    await tester.tap(txt('Customer not home'));
    await settle(tester, 2);
    await _tapVisible(tester, find.text('Take a photo'));
    expect(camera.taken, 1);
    await tester.enterText(find.byType(TextField).last, 'Rang twice');
    await settle(tester, 2);
    await _tapVisible(tester, find.text('Confirm, can’t deliver'));
    await settle(tester, 6);
    expect(api.failures.single['reason'], 'not_home');
    expect(api.failures.single['note'], 'Rang twice');
    expect(api.failures.single['fileKeys'], ['proof/sample-1.jpg']);
    expect(api.uploads, ['proof']);
    expect(txt('Take the bag back to the pharmacy'), findsOneWidget);
    expect(find.byType(DeliveryScreen), findsNothing, reason: 'back home');
    expect(txt('Asha'), findsNothing, reason: 'no longer mine');
    await finish(tester);
  });

  testWidgets('proof of delivery: photos at the door and the cash; Today shows it waiting for approval', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    await _openDelivery(tester, api, _onTheWay);
    await tester.tap(find.text('Delivered').last);
    await settle(tester);
    await tester.tap(txt('Customer doesn’t have the code?'));
    await settle(tester);
    expect(txt('Hand over with a photo'), findsOneWidget);
    // A photo is needed, and the cash ticked.
    await tester.tap(find.text('Send for approval'), warnIfMissed: false);
    await settle(tester, 2);
    expect(api.proofs, isEmpty);

    await _tapVisible(tester, find.text('Take a photo'));
    await _tapVisible(tester, find.text('Take another photo'));
    expect(txt('2 of 3'), findsOneWidget);
    await _tapVisible(tester, txt('I collected ₹155.50 in cash'));
    await _tapVisible(tester, find.text('Send for approval'));
    await settle(tester, 6);
    final p = api.proofs.single;
    expect(p['reason'], 'customer_no_code');
    expect(p['fileKeys'], hasLength(2));
    expect(p['cashAmount'], 15550, reason: 'paise');
    expect(api.idempotencyKeys.where((k) => k.contains('/proof')), hasLength(1));

    await tester.pumpWidget(riderApp(const RiderToday(), api));
    await settle(tester);
    expect(txt('Waiting for approval'), findsOneWidget);
    expect(txt('1 delivery waiting for approval'), findsOneWidget);
    await finish(tester);

    // The pharmacy turns the photo down: the delivery is mine again, and says why.
    api.rejectProof(_onTheWay, 'Photo is blurry');
    await _openDelivery(tester, api, _onTheWay);
    expect(find.byKey(const ValueKey('rider-proof-rejected')), findsOneWidget);
    expect(txt('Pharmacy didn’t accept the photo: Photo is blurry'), findsOneWidget);
    expect(find.text('Delivered'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('calls the server refuses are explained calmly', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    final offer = await _jobOf(tester, api, 'a93cd410-7e21-4b8f-8d55-1a2b3c4d5e6f');
    await tester.pumpWidget(riderApp(DeliveryScreen(job: offer), api));
    await settle(tester);
    await _tapVisible(tester, find.text('Call customer'));
    expect(txt('Accept the delivery first'), findsOneWidget);
    await finish(tester);
  });

  test('proof on an online-paid order with cash is refused; deliver while a proof waits says so', () async {
    final sample = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    final api = RiderApi(sample);
    await api.pickUp(_toPickUp, 'SM-3HD8R');
    await expectLater(api.proof(_toPickUp, 'customer_no_code', fileKeys: ['k'], cashAmount: 100),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_amount')));
    expect(riderErrorText(const ApiException('proof_pending')), 'Waiting for the pharmacy to approve your photo.');
    expect(riderErrorText(const ApiException('call_failed', status: 503)), contains('didn’t go through'));
    // Exotel's answer is a callback; calling_not_configured alone hides Call customer.
    expect(await RiderApi(RiderSampleApi(clock: () => riderTestNow, calling: false)).call(_onTheWay, 'customer'), isNull);
    expect((await api.call(_onTheWay, 'customer'))!.mode, 'callback');
  });

  group('earnings and the shift', () {
    testWidgets('Today shows today’s pay, this week, and the week page', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const RiderToday(), api));
      await settle(tester);
      expect(find.text('Earned today'), findsOneWidget);
      // Two sample deliveries today at ₹40 each.
      expect(find.text('₹80'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(txt('Pay ₹40'), findsWidgets);
      await _tapVisible(tester, find.byKey(const ValueKey('rider-week')));
      expect(find.byType(RiderEarningsScreen), findsOneWidget);
      // 23 Dec 2026 is a Wednesday; yesterday’s delivery is in the same week.
      expect(tester.widget<T>(find.byKey(const ValueKey('rider-week-total'))).text, '₹120');
      expect(txt('From 3 deliveries'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left_rounded));
      await settle(tester);
      expect(txt('14 Dec – 20 Dec'), findsWidgets);
      expect(api.calls.where((c) => c == 'GET /partner/earnings').length, greaterThanOrEqualTo(2));
      await finish(tester);
    });

    testWidgets('pay not set up: no earnings anywhere', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false, payPerDelivery: 0);
      await tester.pumpWidget(riderApp(const RiderToday(), api));
      await settle(tester);
      expect(find.text('Earned today'), findsNothing);
      expect(find.text('This week'), findsNothing);
      expect(txt('Pay ₹'), findsNothing);
      expect(txt('Delivered today'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('online since the switch went on, and for how long', (tester) async {
      phone(tester);
      final clock = TestClock()..now = DateTime(2026, 12, 23, 9, 12);
      final api = RiderSampleApi(clock: clock.call, withOffer: false);
      await tester.runAsync(() => RiderApi(api).setAvailable(true));
      clock.now = DateTime(2026, 12, 23, 14, 32);
      await tester.pumpWidget(riderApp(const RiderToday(), api, clock: clock.call));
      await settle(tester);
      expect(tester.widget<T>(find.byKey(const ValueKey('rider-shift'))).text, 'Online since 9:12 AM · 5 h 20 m');
      await finish(tester);
    });

    test('week math and money', () {
      expect(weekStartOf(DateTime(2026, 12, 23)), DateTime(2026, 12, 21));
      expect(weekStartOf(DateTime(2026, 12, 27)), DateTime(2026, 12, 21));
      expect(rupeesFromPaise(15550), '₹155.50');
      expect(rupeesFromPaise(4000), '₹40');
      expect(hoursText(320), '5 h 20 m');
      expect(hoursText(45), '45 m');
      expect(shiftText(const RiderTotals()), isNull);
      expect(shiftText(const RiderTotals(onlineMinutes: 90)), 'Online today · 1 h 30 m');
    });
  });

  group('offline', () {
    testWidgets('pickup without internet: kept, the page runs ahead, sent once back online with one key', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _toPickUp);
      await tester.tap(find.text('Picked up'));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('rider-code')), 'SM-3HD8R');
      await settle(tester, 2);
      api.offline = true;
      await tester.tap(txt('Confirm pickup'));
      await settle(tester);
      expect(txt('Will send when you’re back online'), findsWidgets);
      expect(txt('“Pickup” is saved on this phone'), findsOneWidget);
      expect(txt('You’re offline'), findsOneWidget);
      expect(find.text('Delivered'), findsOneWidget, reason: 'the next step is ready offline');
      expect(api.pickupCodes, isEmpty);

      // Still offline: the retry fails quietly and keeps it.
      await tester.pump(const Duration(seconds: 2));
      await settle(tester, 2);
      expect(api.pickupCodes, isEmpty);

      api.offline = false;
      await tester.pump(const Duration(seconds: 2));
      await settle(tester, 6);
      expect(api.pickupCodes, ['SM-3HD8R'], reason: 'the typed code is kept');
      expect(txt('is saved on this phone'), findsNothing);
      expect(txt('You’re offline'), findsNothing);
      await finish(tester);
    });

    testWidgets('a lost answer is retried with the same key and done once', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _toPickUp);
      await tester.tap(find.text('Picked up'));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('rider-code')), 'SM-3HD8R');
      await settle(tester, 2);
      api.dropNextAnswer = true;
      await tester.tap(txt('Confirm pickup'));
      await settle(tester);
      expect(api.pickupCodes, hasLength(1), reason: 'done on the server, answer lost');
      await tester.pump(const Duration(seconds: 2));
      await settle(tester, 6);
      final keys = api.idempotencyKeys.where((k) => k.contains('/pickup')).toList();
      expect(keys, hasLength(2));
      expect(keys.first, keys.last, reason: 'the retry sends the same key');
      expect(api.pickupCodes, hasLength(1), reason: 'done once');
      expect(txt('is saved on this phone'), findsNothing);
      await finish(tester);
    });

    testWidgets('a code refused after coming back online is shown to fix', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _toPickUp);
      await tester.tap(find.text('Picked up'));
      await settle(tester);
      await tester.enterText(find.byKey(const ValueKey('rider-code')), 'SM-WRONG');
      await settle(tester, 2);
      api.offline = true;
      await tester.tap(txt('Confirm pickup'));
      await settle(tester);
      api.offline = false;
      await tester.pump(const Duration(seconds: 2));
      await settle(tester, 6);
      expect(txt('wasn’t accepted'), findsOneWidget);
      expect(txt('doesn’t match the bag'), findsOneWidget);
      expect(find.text('Picked up'), findsOneWidget, reason: 'back to the pickup step');
      await _tapVisible(tester, find.text('Fix it'));
      expect(find.byKey(const ValueKey('rider-code')), findsOneWidget);
      await finish(tester);
    });

    testWidgets('the home says when the phone is offline', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const RiderHome(), api));
      await settle(tester);
      expect(txt('You’re offline'), findsNothing);
      // Carrying a delivery, the position goes every second: that call fails.
      api.offline = true;
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(txt('You’re offline'), findsOneWidget);
      api.offline = false;
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(txt('You’re offline'), findsNothing);
      await finish(tester);
    });
  });

  group('appearance and the menu', () {
    testWidgets('the menu: Dark turns the rider screens dark and is kept; Light and Auto follow', (tester) async {
      phone(tester);
      final store = seenTipStore();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const _WithMenu(), api, store: store));
      await settle(tester);
      expect(find.byKey(const ValueKey('rider-dark')), findsNothing);

      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await settle(tester);
      expect(find.text('Contact SarvaMed'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rider-look-dark')));
      await settle(tester);
      expect(find.byKey(const ValueKey('rider-dark')), findsWidgets);
      expect(store.getString(kRiderLookKey), 'dark');

      await tester.tap(find.byKey(const ValueKey('rider-look-light')));
      await settle(tester);
      expect(find.byKey(const ValueKey('rider-dark')), findsNothing);

      // Auto: as the phone is set.
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.tap(find.byKey(const ValueKey('rider-look-auto')));
      await settle(tester);
      expect(find.byKey(const ValueKey('rider-dark')), findsWidgets);
      await finish(tester);
    });

    testWidgets('the choice is remembered on the next start', (tester) async {
      phone(tester);
      final store = seenTipStore();
      unawaited(store.setString(kRiderLookKey, 'dark'));
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const RiderToday(), api, store: store));
      await settle(tester);
      expect(find.byKey(const ValueKey('rider-dark')), findsOneWidget, reason: 'once, not once per screen');
      await finish(tester);
    });

    test('the dark look flips white to a deep blue-grey and navy to off-white', () {
      final white = riderDarkColor(const Color(0xFFFFFFFF));
      final ink = riderDarkColor(const Color(0xFF10243E));
      expect(white.computeLuminance(), lessThan(0.02));
      expect(ink.computeLuminance(), greaterThan(0.6));
      // AA contrast for body text either way.
      final contrast = (ink.computeLuminance() + 0.05) / (white.computeLuminance() + 0.05);
      expect(contrast, greaterThan(7));
    });

    testWidgets('Contact SarvaMed opens the Partner help', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const _WithMenu(), api));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await settle(tester);
      await tester.tap(find.text('Contact SarvaMed'));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('APPEARANCE'), findsNothing, reason: 'the menu closed');
      await finish(tester);
    });
  });

  group('large text and big targets', () {
    testWidgets('can’t deliver and proof sheets, the earnings page', (tester) async {
      _bigTextPhone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _onTheWay);
      expect(tester.takeException(), isNull);
      await _tapVisible(tester, find.text('Can’t deliver'));
      expect(tester.takeException(), isNull);
      await tester.tap(txt('Something else'));
      await settle(tester, 2);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.text('Something else'))).pop();
      await settle(tester);

      await tester.tap(find.text('Delivered').last);
      await settle(tester);
      await tester.tap(txt('Customer doesn’t have the code?'));
      await settle(tester);
      await _tapVisible(tester, find.text('Take a photo'));
      expect(tester.takeException(), isNull);
      await finish(tester);

      await tester.pumpWidget(riderApp(RiderEarningsScreen(weekStart: weekStartOf(riderTestNow)), api));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('on the way: every tap target is at least 48 dp', (tester) async {
      phone(tester);
      final semantics = tester.ensureSemantics();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _onTheWay);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
      await finish(tester);
    });

    testWidgets('the proof sheet and the earnings page: every tap target is at least 48 dp', (tester) async {
      phone(tester);
      final semantics = tester.ensureSemantics();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await _openDelivery(tester, api, _onTheWay);
      await tester.tap(find.text('Delivered').last);
      await settle(tester);
      await tester.tap(txt('Customer doesn’t have the code?'));
      await settle(tester);
      await _tapVisible(tester, find.text('Take a photo'));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await finish(tester);

      await tester.pumpWidget(riderApp(RiderEarningsScreen(weekStart: DateTime(2026, 12, 14)), api));
      await settle(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
      await finish(tester);
    });
  });
}

/// The rider's home with the menu button where the shell puts it.
class _WithMenu extends StatelessWidget {
  const _WithMenu();

  @override
  Widget build(BuildContext context) => Stack(children: [
        const RiderHome(),
        Positioned(
          top: 0,
          right: 0,
          child: SafeArea(
            child: Consumer(
              builder: (c, ref, _) => RiderIconButton(icon: Icons.more_horiz_rounded, label: 'Menu', onTap: () => showRiderMenu(c, ref)),
            ),
          ),
        ),
      ]);
}
