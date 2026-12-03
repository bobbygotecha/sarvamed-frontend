import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/data/addresses.dart';
import 'package:sarvamed/native/data/doctors.dart';
import 'package:sarvamed/native/data/doses.dart';
import 'package:sarvamed/native/data/family.dart';
import 'package:sarvamed/native/data/labs.dart';
import 'package:sarvamed/native/data/records.dart';
import 'package:sarvamed/native/screens/addresses.dart';
import 'package:sarvamed/native/screens/doses.dart';
import 'package:sarvamed/native/screens/records.dart';

import '../helpers.dart';

/// Screens and data together, against the in-memory API.
Future<ProviderContainer> _pump(WidgetTester tester, Widget screen, {FakeApi? api}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api ?? FakeApi())]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(home: screen)));
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return container;
}

Finder _t(String s) => find.textContaining(s, findRichText: true);

void main() {
  setUpAll(loadAppFonts);

  group('data layer', () {
    test('family puts the account holder first and names people kindly', () async {
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(FakeApi())]);
      addTearDown(c.dispose);
      final f = await c.read(familyProvider.future);
      expect(f.first.isSelf, isTrue);
      expect(f.map((m) => m.short), containsAll(['You', 'Papa', 'Maa']));
    });

    test('records: newest first, prescription validity, lab flags', () async {
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(FakeApi())]);
      addTearDown(c.dispose);
      final r = await c.read(recordsProvider.future);
      expect(r.first.date.isAfter(r.last.date), isTrue);
      final hba1c = r.firstWhere((x) => x.title.startsWith('HbA1c'));
      expect(hba1c.badge, ('2 flagged', 1));
      expect(hba1c.screen, 'Analysis');
      expect(r.firstWhere((x) => x.title == 'Dr. Arjun Menon').badge.$1, 'Expired');
    });

    test('doses: the first one not taken is due, per person; marking moves it on', () async {
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(FakeApi())]);
      addTearDown(c.dispose);
      final sub = c.listen(dosesProvider, (_, __) {});
      addTearDown(sub.close);
      final all = await c.read(dosesProvider.future);
      final papa = all.where((d) => d.memberId == 2).toList();
      expect(papa.where((d) => d.status == 'due').length, 1);
      final due = papa.firstWhere((d) => d.status == 'due');
      await c.read(dosesProvider.notifier).act(due, 'taken');
      final after = c.read(dosesProvider).requireValue.where((d) => d.memberId == 2).toList();
      expect(after.firstWhere((d) => d.id == due.id).status, 'taken');
      expect(after.where((d) => d.status == 'due').single.name, 'Atorvastatin 10 mg');
    });

    test('doctors: list, slots and a booked consult at the chosen time and fee', () async {
      final api = FakeApi();
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api)]);
      addTearDown(c.dispose);
      final docs = await c.read(doctorsProvider.future);
      final rohan = docs.firstWhere((d) => d.name == 'Dr. Rohan Verma');
      expect(rohan.online, isTrue);
      expect(rohan.fee, 399);
      expect(docs.where((d) => d.female).length, 2);
      final slots = await c.read(slotsProvider(rohan.id).future);
      expect(slots.length, greaterThan(1));
      final booked = Map<String, dynamic>.from(await api.send('POST', '/consultations', body: {
        'doctorId': rohan.id,
        'familyMemberId': 2,
        'mode': 'audio',
        'startAt': slots[1].at.toUtc().toIso8601String(),
      }) as Map);
      expect(booked['fee'], '349.00');
      expect(DateTime.parse('${booked['startAt']}'), slots[1].at.toUtc());
      expect((booked['patient'] as Map)['name'], 'Rajesh Sharma');
    });

    test('labs: catalog, slots and a booking for two people', () async {
      final api = FakeApi();
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api)]);
      addTearDown(c.dispose);
      final cat = await c.read(labCatalogProvider.future);
      final diabetes = cat.firstWhere((x) => x.name == 'Diabetes care');
      expect(diabetes.package, isTrue);
      expect(diabetes.off, 42);
      expect(diabetes.fasting, isTrue);
      expect(cat.firstWhere((x) => x.name == 'HbA1c').fasting, isFalse);
      final slots = await c.read(labSlotsProvider.future);
      expect(slots, isNotEmpty);
      final b = Map<String, dynamic>.from(await api.send('POST', '/lab-bookings', body: {
        'testIds': [diabetes.id],
        'familyMemberIds': [2, 3],
        'slotId': slots.first.id,
      }) as Map);
      expect((b['amounts'] as Map)['total'], '1398.00');
      expect((b['patients'] as List).length, 2);
    });

    test('addresses: add, make default, delete', () async {
      final api = FakeApi();
      final c = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(api)]);
      addTearDown(c.dispose);
      await api.send('POST', '/addresses',
          body:
              const Address(label: 'other', name: 'Sunita Sharma', mobile: '9845000000', line: '7 MG Road', city: 'Pune', pincode: '411001')
                  .toJson());
      var list = await c.read(addressesProvider.future);
      final added = list.firstWhere((a) => a.line == '7 MG Road');
      expect(added.title, 'Sunita’s place');
      await api.send('POST', '/addresses/${added.id}/default');
      c.invalidate(addressesProvider);
      list = await c.read(addressesProvider.future);
      expect(list.first.id, added.id);
      expect(list.first.isDefault, isTrue);
      await api.send('DELETE', '/addresses/${added.id}');
      c.invalidate(addressesProvider);
      list = await c.read(addressesProvider.future);
      expect(list.any((a) => a.id == added.id), isFalse);
      expect(list.where((a) => a.isDefault).length, 1);
    });
  });

  group('screens', () {
    testWidgets('Records filters by person and by kind', (tester) async {
      await _pump(tester, const RecordsScreen());
      expect(_t('7 records for your family'), findsOneWidget);
      expect(_t('Dr. Rohan Verma'), findsOneWidget);
      await tester.tap(_t('Maa').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_t('Dr. Rohan Verma'), findsNothing);
      expect(_t('Dr. Kavita Iyer'), findsOneWidget);
      await tester.tap(_t('Insights').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_t('Insights · all normal'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Dose tracker marks a dose and the count goes down', (tester) async {
      await _pump(tester, const DoseTrackerScreen());
      expect(_t('Papa has 2 doses left'), findsOneWidget);
      await tester.tap(_t('I took it'));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(_t('Papa has 1 dose left'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Addresses show the saved list from the API', (tester) async {
      await _pump(tester, const AddressesScreen());
      expect(_t('3 addresses'), findsOneWidget);
      expect(_t('Flat 302, 5th Block, Koramangala'), findsOneWidget);
      expect(_t('Rajesh’s place'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
