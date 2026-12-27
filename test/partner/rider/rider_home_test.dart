import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';

import '../../helpers.dart';
import 'rider_test_support.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('home lists my deliveries, today’s totals and never a medicine name', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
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
    await finish(tester);
  });

  testWidgets('going available sends my position while I have a delivery', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    final gps = FakeRiderLocation();
    await tester.pumpWidget(riderApp(const RiderHome(), api, location: gps));
    await settle(tester);
    expect(api.sentLocations, isEmpty, reason: 'nothing is sent while off duty');

    await tester.tap(txt('Off duty').first);
    await settle(tester);
    expect(api.online, isTrue);
    expect(txt('Available'), findsWidgets);
    expect(gps.watching, 1);
    expect(api.sentLocations, isNotEmpty);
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

  testWidgets('picked up needs the seal code on the bag', (tester) async {
    phone(tester);
    final api = RiderSampleApi(clock: () => riderTestNow);
    await tester.pumpWidget(riderApp(const RiderHome(), api));
    await settle(tester);

    await tester.tap(txt('Ready for pickup'));
    await settle(tester);
    expect(txt('Collect the sealed bag'), findsOneWidget);
    expect(txt('Directions'), findsWidgets);
    expect(txt('Call store'), findsOneWidget);
    // No seal code on screen: the rider reads it off the bag.
    expect(txt('SM-3HD8R'), findsNothing);

    await tester.tap(txt('Picked up'));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('rider-code')), 'SM-WRONG');
    await settle(tester, 2);
    await tester.tap(txt('Confirm pickup'));
    await settle(tester);
    expect(txt('doesn’t match the bag'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('rider-code')), 'sm-3hd8r');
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
    expect(txt('Your deliveries'), findsOneWidget, reason: 'back on the list');
    expect(txt('Cash to collect'), findsNothing);

    await tester.pumpWidget(riderApp(const TodayScreen(), api));
    await settle(tester);
    expect(txt('Short by ₹5.50'), findsOneWidget);
    expect(txt('With you'), findsWidgets);
    await finish(tester);
  });
}

/// The sample's codes.
class SampleCodes {
  static const delivery = RiderSampleApi.deliveryCode;
}
