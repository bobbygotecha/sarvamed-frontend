import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/data/records.dart';
import 'package:sarvamed/native/data/rx_read.dart';
import 'package:sarvamed/native/data/tracking.dart';
import 'package:sarvamed/native/screens/rx_review.dart';

import '../helpers.dart';

void main() {
  group('records', () {
    test('a prescription the pharmacy rejected stays, says so, and opens through its order', () {
      final r = HealthRecord.fromJson({
        'id': '6f1c2d3e-0000-4000-8000-000000000001',
        'familyMemberId': 2,
        'type': 'prescription',
        'kind': 'prescription',
        'title': 'Prescription · order #B26AA809',
        'source': 'order',
        'orderId': 'b26aa809-0000-4000-8000-000000000002',
        'orderStatus': 'rejected',
        'recordDate': '2026-12-20',
      });
      expect(r.id, '6f1c2d3e-0000-4000-8000-000000000001');
      expect(r.orderId, 'b26aa809-0000-4000-8000-000000000002');
      expect(r.notAccepted, isTrue);
      expect(r.badge, ('Not accepted', 1));
      expect(r.summary, 'Not accepted by pharmacy');
    });

    test('an accepted order prescription and a plain upload read as before', () {
      final ok = HealthRecord.fromJson({'id': 'x', 'type': 'prescription', 'title': 't', 'source': 'order', 'orderId': 'o', 'orderStatus': 'delivered'});
      expect(ok.notAccepted, isFalse);
      expect(ok.badge.$1, 'Valid');
      expect(ok.summary, 'From an order');
      final plain = HealthRecord.fromJson({'id': 7, 'type': 'prescription', 'title': 't'});
      expect(plain.id, '7');
      expect(plain.orderId, isNull);
      expect(plain.orderStatus, isNull);
    });
  });

  group('rider tracking', () {
    test('reads the contract shape (location, destination)', () {
      final f = RiderFix.fromJson({
        'status': 'out_for_delivery',
        'partner': {'name': 'Vikram', 'mobile': '08045670000'},
        'location': {'lat': 12.93, 'lng': 77.62, 'updatedAt': '2026-12-23T10:00:00Z'},
        'destination': {'lat': 12.9352, 'lng': 77.6245},
        'etaMinutes': 4,
      });
      expect(f.name, 'Vikram');
      expect(f.hasLocation, isTrue);
      expect(f.updatedAt, isNotNull);
      expect(f.kmAway, closeTo(0.75, 0.1));
      expect(f.mapsUrl, contains('query=12.93,77.62'));
    });

    test('reads the server shape (position on the partner) with the order address', () {
      final f = RiderFix.fromJson({
        'status': 'out_for_delivery',
        'partner': {'name': 'Asha', 'lat': 21.762, 'lng': 72.151, 'updatedAt': '2026-12-23T10:00:00Z'},
      }, destination: {'lat': 21.77, 'lng': 72.151});
      expect(f.hasLocation, isTrue);
      expect(f.kmAway, closeTo(0.89, 0.05));
    });

    test('no position: nothing made up', () {
      final f = RiderFix.fromJson({'status': 'out_for_delivery'});
      expect(f.hasLocation, isFalse);
      expect(f.kmAway, isNull);
      expect(f.mapsUrl, isNull);
      expect(distanceText(0.42), '400 m');
      expect(distanceText(3.24), '3.2 km');
    });
  });

  group('prescription reading', () {
    Future<RxScan> scan(String status) async {
      final api = FakeApi()..readStatus = status;
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api)]);
      addTearDown(c.dispose);
      await c.read(rxScanProvider.notifier).start();
      return c.read(rxScanProvider);
    }

    test('done: doctor, date, medicines and catalogue matches', () async {
      final s = await scan('done');
      final r = s.read!;
      expect(s.keys, isNotEmpty);
      expect(r.status, 'done');
      expect(r.done, isTrue);
      expect(r.readId, isNotNull);
      expect(r.doctorName, 'Dr. Meera Rao');
      expect(r.medicines.length, 4);
      expect(r.matched.length, 3);
      expect(r.unmatched.single.label, 'Ecosprin 75 mg');
      expect(r.matched.first.match!.price, 142);
    });

    for (final st in ['unclear', 'not_prescription', 'failed']) {
      test('$st: no medicines claimed', () async {
        final r = (await scan(st)).read!;
        expect(r.status, st);
        expect(r.done, isFalse);
        expect(r.medicines, isEmpty);
      });
    }

    test('an older server without the route counts as failed', () async {
      final r = (await scan('missing')).read!;
      expect(r.status, 'failed');
      expect(r.readId, isNull);
    });

    test('an unknown status is not trusted', () {
      expect(RxRead.fromJson({'status': 'great', 'medicines': [{'name': 'X'}]}).status, 'failed');
      expect(RxRead.fromJson({'isPrescription': false}).status, 'not_prescription');
    });
  });

  group('review screen', () {
    Future<void> pump(WidgetTester tester, String status) async {
      await loadAppFonts();
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = FakeApi()..readStatus = status;
      await tester.pumpWidget(ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: const MaterialApp(home: RxReviewScreen()),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('done: real summary and both choices', (tester) async {
      await pump(tester, 'done');
      expect(find.text('Looks clear'), findsOneWidget);
      // (the sample page itself also reads "Dr. Meera Rao")
      expect(find.text('Dr. Meera Rao · 18 Nov 2026 · 4 medicines'), findsOneWidget);
      expect(find.textContaining('Ecosprin 75 mg'), findsOneWidget);
      expect(find.text('Order everything prescribed'), findsOneWidget);
      expect(find.text('Let me choose medicines'), findsOneWidget);
    });

    testWidgets('unclear: the pharmacist reads it, no ordering everything', (tester) async {
      await pump(tester, 'unclear');
      expect(find.text('We couldn’t read it clearly'), findsOneWidget);
      expect(find.text('Order everything prescribed'), findsNothing);
      expect(find.text('Looks clear'), findsNothing);
    });

    testWidgets('not a prescription: a warning and a way to retake', (tester) async {
      await pump(tester, 'not_prescription');
      expect(find.text('This doesn’t look like a prescription'), findsOneWidget);
      expect(find.text('Retake'), findsOneWidget);
      expect(find.text('Send for verification'), findsOneWidget);
    });

    testWidgets('failed or missing: no claims', (tester) async {
      for (final st in ['failed', 'missing']) {
        await pump(tester, st);
        expect(find.text('The pharmacy will read your prescription and send a quote.'), findsOneWidget);
        expect(find.text('Looks clear'), findsNothing);
        expect(find.text('Order everything prescribed'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
