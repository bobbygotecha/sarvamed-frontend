import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/device/media.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/live_events.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/rider/rider_api.dart';
import 'package:sarvamed/partner/rider/rider_links.dart';
import 'package:sarvamed/partner/rider/rider_location.dart';
import 'package:sarvamed/partner/rider/rider_providers.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/rider_ui.dart';

/// A phone that is always at one place.
class FakeRiderLocation implements RiderLocationSource {
  FakeRiderLocation({this.access = RiderLocationAccess.granted});
  RiderLocationAccess access;
  int watching = 0;
  final List<RiderLocationAccess> settingsOpened = [];

  @override
  Future<RiderLocationAccess> ensurePermission() async => access;

  @override
  Future<RiderLocationAccess> check() async => access;

  @override
  Future<void> openSettings(RiderLocationAccess why) async => settingsOpened.add(why);

  @override
  Stream<RiderFix> watch() {
    watching++;
    return Stream.value(const RiderFix(21.7600, 72.1500));
  }
}

/// Records the links the rider's screens open (Maps, the dialler). Links
/// whose scheme is in [missing] are refused, as for an app not installed.
class FakeRiderLinks extends RiderLinks {
  FakeRiderLinks({this.missing = const {}});
  final Set<String> missing;
  final List<Uri> opened = [];
  final List<Uri> tried = [];

  @override
  Future<bool> open(Uri uri) async {
    tried.add(uri);
    if (missing.contains(uri.scheme)) return false;
    opened.add(uri);
    return true;
  }
}

/// A camera that "takes" a sample photo each time.
class FakeRiderCamera {
  int taken = 0;
  Future<PickedPage?> call() async {
    taken++;
    return PickedPage(path: 'test/share/anatomy_sample.jpg', mime: 'image/jpeg', size: 1200 + taken);
  }
}

/// Today in the tests.
final riderTestNow = DateTime(2026, 12, 23, 15, 0);

/// A clock the tests move by hand.
class TestClock {
  DateTime now = riderTestNow;
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
}

/// The battery tip already seen, so it doesn't cover the screen.
KeyValueStore seenTipStore() {
  final store = InMemoryStore();
  unawaited(store.setString(kRiderBatteryTipKey, '1'));
  return store;
}

Widget riderApp(
  Widget home,
  RiderSampleApi api, {
  RiderLocationSource? location,
  DateTime Function()? clock,
  Stream<PartnerEvent>? events,
  KeyValueStore? store,
  FakeRiderLinks? links,
  FakeRiderCamera? camera,
  List<Override> extra = const [],
}) =>
    ProviderScope(
      overrides: [
        ...extra,
        riderApiProvider.overrideWith((ref) => RiderApi(api, connection: ref.watch(riderConnectionProvider))),
        riderLinksProvider.overrideWithValue(links ?? FakeRiderLinks()),
        riderCameraProvider.overrideWithValue((camera ?? FakeRiderCamera()).call),
        riderOutboxRetryProvider.overrideWithValue(const Duration(seconds: 1)),
        riderLocationSourceProvider.overrideWithValue(location ?? FakeRiderLocation()),
        riderLocationIntervalProvider.overrideWithValue(const Duration(seconds: 1)),
        clockProvider.overrideWithValue(clock ?? () => riderTestNow),
        partnerEventsProvider.overrideWith((ref) => events ?? const Stream<PartnerEvent>.empty()),
        keyValueStoreProvider.overrideWithValue(store ?? seenTipStore()),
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

/// Keeps an events stream open for a test.
StreamController<PartnerEvent> eventsController() => StreamController<PartnerEvent>.broadcast();
