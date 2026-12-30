import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/partner/rider/delivery_screen.dart';
import 'package:sarvamed/partner/rider/rider_api.dart';
import 'package:sarvamed/partner/rider/rider_home.dart';
import 'package:sarvamed/partner/rider/rider_sample.dart';
import 'package:sarvamed/partner/rider/today_screen.dart';

import '../helpers.dart';
import '../partner/rider/rider_test_support.dart';

/// Pixel checks for the rider's screens in the Partner app, on sample data.
/// Refresh as for screens_golden_test.dart. RiderHome shows the offer card
/// (its countdown is fixed by the test clock). RiderHome and RiderToday are
/// tab bodies here, without the Partner shell's header and footer.
void main() {
  setUpAll(loadAppFonts);

  final screens = <String, Widget Function()>{
    'RiderHome': () => const RiderHome(),
    'RiderToday': () => const RiderToday(),
    'RiderHistory': () => const RiderHistoryScreen(),
    'RiderDelivery': () => DeliveryScreen(job: _job),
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

final _job = RiderJob.fromJson(const {
  'publicId': 'b26aa809-4f89-41d3-9a0c-0305e82c3301',
  'status': 'out_for_delivery',
  'assignmentStatus': 'accepted',
  'customerName': 'Asha',
  'customerPhone': '98XXXXX210',
  'deliveryAddress': {'addressLine': '12 Crescent Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364002'},
  'itemCount': 3,
  'amountToCollect': '155.50',
  'paymentMethod': 'cash',
  'store': {
    'name': 'Shree Medical Store',
    'mobile': '9000000002',
    'address': {'addressLine': '1 Test Road', 'area': 'Kaliyabid', 'city': 'Bhavnagar', 'pincode': '364001'},
  },
});
