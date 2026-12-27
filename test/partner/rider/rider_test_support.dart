import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/partner/rider/rider_api.dart';
import 'package:sarvamed/partner/rider/rider_location.dart';
import 'package:sarvamed/partner/rider/rider_providers.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';

/// A phone that is always at one place.
class FakeRiderLocation implements RiderLocationSource {
  FakeRiderLocation({this.allow = true});
  final bool allow;
  int watching = 0;

  @override
  Future<bool> ensurePermission() async => allow;

  @override
  Stream<RiderFix> watch() {
    watching++;
    return Stream.value(const RiderFix(21.7600, 72.1500));
  }
}

/// Today in the tests.
final riderTestNow = DateTime(2026, 12, 23, 15, 0);

Widget riderApp(Widget home, RiderSampleApi api, {RiderLocationSource? location}) => ProviderScope(
      overrides: [
        riderApiProvider.overrideWithValue(RiderApi(api)),
        riderLocationSourceProvider.overrideWithValue(location ?? FakeRiderLocation()),
        riderLocationIntervalProvider.overrideWithValue(const Duration(seconds: 1)),
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, home: home),
    );

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(tester.view.reset);
}

Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder txt(String s) => find.textContaining(s, findRichText: true);

/// Lets toasts fade and closes the app, so no timer is left running.
Future<void> finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}
