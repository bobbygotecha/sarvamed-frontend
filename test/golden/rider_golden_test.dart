import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';

import '../helpers.dart';
import '../partner/rider/rider_test_support.dart';

/// Pixel checks for the rider's screens in the Partner app, on sample data.
/// Refresh as for screens_golden_test.dart.
void main() {
  setUpAll(loadAppFonts);

  final screens = <String, Widget Function()>{
    'RiderHome': () => const RiderHome(),
    'RiderToday': () => const TodayScreen(),
  };
  for (final e in screens.entries) {
    final file = File('test/golden/goldens/${e.key}.png');
    testWidgets('${e.key} looks as approved', skip: !file.existsSync() && !autoUpdateGoldenFiles, (tester) async {
      phone(tester);
      await tester.pumpWidget(riderApp(e.value(), RiderSampleApi(clock: () => riderTestNow)));
      await settle(tester, 8);
      tester.takeException();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}.png'));
      await finish(tester);
    });
  }
}
