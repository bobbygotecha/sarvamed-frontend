import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/order_alert.dart';
import 'package:sarvamed/partner/push.dart';
import 'package:sarvamed/partner/rider/delivery_screen.dart';
import 'package:sarvamed/partner/rider/rider_api.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_location.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/rider_ui.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';

import '../../helpers.dart';
import 'rider_test_support.dart';

const _onTheWay = 'b26aa809-4f89-41d3-9a0c-0305e82c3301';
const _toPickUp = 'c41be221-8a10-4c55-b0f2-6f3e91d2a7b4';
const _offer = 'a93cd410-7e21-4b8f-8d55-1a2b3c4d5e6f';

class _Rings extends OrderAlert {
  final titles = <String>[];

  @override
  Future<void> ring({required String title, required String body, void Function()? onOpen}) async => titles.add(title);
}

class _Push implements PartnerPush {
  int deleted = 0;

  @override
  Future<void> createChannels() async {}

  @override
  Future<void> deleteToken() async => deleted++;

  @override
  Stream<Map<String, dynamic>> get messages => const Stream.empty();

  @override
  Stream<String> get opened => const Stream.empty();

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefreshed => const Stream.empty();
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

Future<RiderJob> _jobOf(WidgetTester tester, RiderSampleApi api, String id) async =>
    (await tester.runAsync(() => RiderApi(api).job(id)))!;

/// Scrolls the screen to the end, a step at a time, so every part is built.
Future<void> _scrollThrough(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('the location rule', () {
    test('share while Available or carrying an accepted delivery, every 20 s', () {
      expect(kRiderLocationInterval, const Duration(seconds: 20));
      expect(riderSharesLocation(available: true, carrying: false), isTrue);
      expect(riderSharesLocation(available: false, carrying: true), isTrue);
      expect(riderSharesLocation(available: true, carrying: true), isTrue);
      expect(riderSharesLocation(available: false, carrying: false), isFalse);
    });

    testWidgets('off duty with nothing to carry stops sharing', (tester) async {
      final gps = FakeRiderLocation();
      final sent = <(double, double)>[];
      final t = RiderLocationTracker(source: gps, send: (a, b) async => sent.add((a, b)), interval: const Duration(seconds: 1));
      await t.update(available: true, onDelivery: false);
      await tester.pump();
      expect(t.running, isTrue);
      await t.update(available: false, onDelivery: true);
      expect(t.running, isTrue, reason: 'still carrying');
      await t.update(available: false, onDelivery: false);
      expect(t.running, isFalse);
      final n = sent.length;
      await tester.pump(const Duration(seconds: 3));
      expect(sent.length, n);
      t.dispose();
    });

    testWidgets('location taken away: stops, says so, and starts again once allowed', (tester) async {
      final gps = FakeRiderLocation();
      final sent = <(double, double)>[];
      final t = RiderLocationTracker(source: gps, send: (a, b) async => sent.add((a, b)), interval: const Duration(seconds: 1));
      await t.update(available: true, onDelivery: false);
      await tester.pump();
      await tester.pump();
      expect(sent, isNotEmpty);

      gps.access = RiderLocationAccess.denied;
      final n = sent.length;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(t.running, isFalse);
      expect(t.access.value, RiderLocationAccess.denied);
      await tester.pump(const Duration(seconds: 3));
      expect(sent.length, n, reason: 'no stale position is sent');

      gps.access = RiderLocationAccess.granted;
      await t.retry();
      await tester.pump();
      await tester.pump();
      expect(t.running, isTrue);
      expect(t.access.value, RiderLocationAccess.granted);
      expect(sent.length, greaterThan(n));
      t.dispose();
    });

    testWidgets('signed out: stops for good, even while carrying', (tester) async {
      final t = RiderLocationTracker(source: FakeRiderLocation(), send: (a, b) async {}, interval: const Duration(seconds: 1));
      await t.update(available: true, onDelivery: true);
      expect(t.running, isTrue);
      t.stopForSignOut();
      expect(t.running, isFalse);
      await t.update(available: true, onDelivery: true);
      expect(t.running, isFalse);
      expect(t.wanted, isFalse);
      t.dispose();
    });
  });

  testWidgets('sign out from the shell: off duty, location stops, then partnerSignOut (push token deleted)', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
    final push = _Push();
    await tester.pumpWidget(riderApp(const _ShellLike(), api, extra: [
      sampleDataProvider.overrideWith((ref) => true),
      partnerPushProvider.overrideWithValue(push),
    ]));
    await settle(tester);
    await tester.tap(txt('Off duty').first);
    await settle(tester);
    expect(api.online, isTrue);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.byType(RiderIconButton));
    await settle(tester);
    expect(txt('still have deliveries'), findsOneWidget);
    await tester.tap(find.text('Sign out').last);
    await settle(tester);
    expect(api.online, isFalse, reason: 'off duty before signing out');
    expect(push.deleted, 1, reason: 'partnerSignOut unregistered this phone');
    final sent = api.sentLocations.length;
    await tester.pump(const Duration(seconds: 3));
    await settle(tester, 2);
    expect(api.sentLocations.length, sent, reason: 'nothing is sent after sign-out, even with a delivery on');
    await finish(tester);
  });

  testWidgets('sign out can be cancelled: still on duty, still sharing', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false, withJobs: false);
    final push = _Push();
    await tester.pumpWidget(riderApp(const _ShellLike(), api, extra: [partnerPushProvider.overrideWithValue(push)]));
    await settle(tester);
    await tester.tap(txt('Off duty').first);
    await settle(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byType(RiderIconButton));
    await settle(tester);
    expect(txt('go off duty'), findsOneWidget, reason: 'nothing to carry');
    await tester.tap(find.text('Cancel').last);
    await settle(tester);
    expect(api.online, isTrue);
    expect(push.deleted, 0);
    final sent = api.sentLocations.length;
    await tester.pump(const Duration(seconds: 2));
    await settle(tester, 2);
    expect(api.sentLocations.length, greaterThan(sent));
    await finish(tester);
  });

  group('push', () {
    testWidgets('a tapped notification opens its delivery', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const RiderHome(), api));
      await settle(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(RiderHome)));
      container.read(pushOpenedOrderProvider.notifier).state = _onTheWay;
      await settle(tester);
      expect(find.byType(DeliveryScreen), findsOneWidget);
      expect(txt('Asha'), findsWidgets);
      expect(container.read(pushOpenedOrderProvider), isNull, reason: 'handled once');
      await finish(tester);
    });

    testWidgets('a notification that opened the app opens its delivery once home is up', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      await tester.pumpWidget(riderApp(const RiderHome(), api, extra: [pushOpenedOrderProvider.overrideWith((ref) => _toPickUp)]));
      await settle(tester);
      expect(find.byType(DeliveryScreen), findsOneWidget);
      expect(txt('Ravi'), findsWidgets);
      await finish(tester);
    });

    testWidgets('a tapped offer shows its card on the home; a gone one says so', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow);
      await tester.pumpWidget(riderApp(const RiderHome(), api));
      await settle(tester);
      final container = ProviderScope.containerOf(tester.element(find.byType(RiderHome)));
      container.read(pushOpenedOrderProvider.notifier).state = _offer;
      await settle(tester);
      expect(find.byType(DeliveryScreen), findsNothing);
      expect(find.byKey(const ValueKey('offer-$_offer')), findsOneWidget);

      container.read(pushOpenedOrderProvider.notifier).state = 'gone-offer';
      await settle(tester);
      expect(txt('no longer open'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('a push while open shows the new offer at once and rings once', (tester) async {
      phone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow);
      final pushes = StreamController<Map<String, dynamic>>.broadcast();
      addTearDown(pushes.close);
      final rings = _Rings();
      await tester.pumpWidget(riderApp(const RiderHome(), api, extra: [
        partnerPushMessagesProvider.overrideWith((ref) => pushes.stream),
        orderAlertProvider.overrideWithValue(rings),
      ]));
      await settle(tester);
      expect(rings.titles, isEmpty, reason: 'no ring for what was there on opening');

      api.addOffer('new-offer');
      pushes.add({'orderId': 'new-offer', 'event': 'offered'});
      await settle(tester);
      expect(find.byKey(const ValueKey('offer-new-offer')), findsOneWidget);
      expect(rings.titles, ['New delivery']);

      // The same offer again (another push, a live event, the timer): no second ring.
      pushes.add({'orderId': 'new-offer', 'event': 'offered'});
      await settle(tester);
      expect(rings.titles, hasLength(1));
      await finish(tester);
    });
  });

  group('large text (1.6) on a small phone', () {
    testWidgets('home with an offer and deliveries', (tester) async {
      _bigTextPhone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow);
      await tester.pumpWidget(riderApp(const RiderHome(), api));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(MediaQuery.textScalerOf(tester.element(find.text('Off duty').first)).scale(10), closeTo(16, 0.01));
      await _scrollThrough(tester);
      await finish(tester);
    });

    testWidgets('the decline sheet', (tester) async {
      _bigTextPhone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow);
      await tester.pumpWidget(riderApp(const RiderHome(), api));
      await settle(tester);
      // To the middle of the screen, clear of the header.
      unawaited(Scrollable.ensureVisible(tester.element(find.text('Decline')), alignment: 0.5));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Decline'));
      await settle(tester);
      expect(txt('Something else'), findsOneWidget);
      await tester.tap(txt('Something else'));
      await settle(tester, 2);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('a delivery to pick up and one to deliver, with the code sheet', (tester) async {
      _bigTextPhone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      final pickup = await _jobOf(tester, api, _toPickUp);
      await tester.pumpWidget(riderApp(DeliveryScreen(job: pickup), api));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await _scrollThrough(tester);

      final onTheWay = await _jobOf(tester, api, _onTheWay);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(riderApp(DeliveryScreen(job: onTheWay), api));
      await settle(tester);
      await _scrollThrough(tester);
      await tester.tap(find.text('Delivered').last);
      await settle(tester);
      expect(txt('I collected'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester);
    });

    testWidgets('today and history', (tester) async {
      _bigTextPhone(tester);
      final api = RiderSampleApi(clock: () => riderTestNow);
      await tester.pumpWidget(riderApp(const RiderToday(), api));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await _scrollThrough(tester);
      await finish(tester);

      await tester.pumpWidget(riderApp(const RiderHistoryScreen(), api));
      await settle(tester);
      expect(tester.takeException(), isNull);
      await _scrollThrough(tester);
      await finish(tester);
    });
  });

  group('one-handed use', () {
    testWidgets('home: every tap target is at least 48 dp, icon buttons are named', (tester) async {
      phone(tester);
      final semantics = tester.ensureSemantics();
      final api = RiderSampleApi(clock: () => riderTestNow);
      await tester.pumpWidget(riderApp(const RiderHome(), api));
      await settle(tester);
      expect(tester.getSize(find.widgetWithText(RiderLink, 'Decline')).height, greaterThanOrEqualTo(kRiderMinTap));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
      await finish(tester);
    });

    testWidgets('delivery: every tap target is at least 48 dp, back is named', (tester) async {
      phone(tester);
      final semantics = tester.ensureSemantics();
      final api = RiderSampleApi(clock: () => riderTestNow, withOffer: false);
      final job = await _jobOf(tester, api, _toPickUp);
      await tester.pumpWidget(riderApp(DeliveryScreen(job: job), api));
      await settle(tester);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      expect(tester.getSize(find.byType(RiderBack)).shortestSide, greaterThanOrEqualTo(kRiderMinTap));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
      await finish(tester);
    });

    testWidgets('today: every tap target is at least 48 dp', (tester) async {
      phone(tester);
      final semantics = tester.ensureSemantics();
      final api = RiderSampleApi(clock: () => riderTestNow);
      await tester.pumpWidget(riderApp(const RiderToday(), api));
      await settle(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
      await finish(tester);
    });
  });
}

/// What the Partner shell does for a rider: the Deliveries body, with a
/// sign-out button in its header that calls [riderSignOut].
class _ShellLike extends StatelessWidget {
  const _ShellLike();

  @override
  Widget build(BuildContext context) => Stack(children: [
        const RiderHome(),
        Positioned(
          top: 0,
          right: 0,
          child: SafeArea(
            child: Consumer(
              builder: (c, ref, _) => RiderIconButton(icon: Icons.logout_rounded, label: 'Sign out', onTap: () => riderSignOut(c, ref)),
            ),
          ),
        ),
      ]);
}
