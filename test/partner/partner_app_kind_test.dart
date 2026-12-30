import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/partner/partner_config.dart';
import 'package:sarvamed/partner/partner_home.dart';
import 'package:sarvamed/partner/partner_providers.dart';
import 'package:sarvamed/partner/pharmacy/fake_pharmacy_api.dart';
import 'package:sarvamed/partner/pharmacy/pharmacy_home.dart';

Future<void> _settle(WidgetTester tester, {int times = 8}) async {
  for (var i = 0; i < times; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('SARVAMED_APP', () {
    test('parses the build setting; anything else is the all-roles Partner app', () {
      expect(PartnerAppKind.parse('pharmacy'), PartnerAppKind.pharmacy);
      expect(PartnerAppKind.parse('rider'), PartnerAppKind.rider);
      expect(PartnerAppKind.parse('partner'), PartnerAppKind.partner);
      expect(PartnerAppKind.parse(''), PartnerAppKind.partner);
      expect(PartnerAppKind.pharmacy.title, 'SarvaMed Pharmacy');
      expect(PartnerAppKind.rider.title, 'SarvaMed Rider');
    });

    test('the Pharmacy and Rider apps only take their own role; Partner takes every role', () {
      for (final role in ['medical', 'partner', 'admin', 'customer']) {
        expect(wrongAppMessage(PartnerAppKind.partner, role), isNull);
      }
      expect(wrongAppMessage(PartnerAppKind.pharmacy, 'medical'), isNull);
      expect(wrongAppMessage(PartnerAppKind.rider, 'partner'), isNull);
      expect(wrongAppMessage(PartnerAppKind.pharmacy, 'partner'), 'This number is a rider account — use the SarvaMed Rider app');
      expect(wrongAppMessage(PartnerAppKind.rider, 'medical'), 'This number is a pharmacy account — use the SarvaMed Pharmacy app');
      expect(wrongAppMessage(PartnerAppKind.rider, 'admin'), contains('SarvaMed Partner app'));
      expect(wrongAppMessage(PartnerAppKind.pharmacy, 'customer'), contains('not registered as a pharmacy'));
    });

    test('sample mode starts the Pharmacy and Rider apps on their own role', () {
      String roleFor(PartnerAppKind kind) {
        final c = ProviderContainer(overrides: [partnerAppKindProvider.overrideWithValue(kind)]);
        addTearDown(c.dispose);
        return c.read(sampleRoleProvider);
      }

      expect(roleFor(PartnerAppKind.pharmacy), 'medical');
      expect(roleFor(PartnerAppKind.rider), 'partner');
      expect(roleFor(PartnerAppKind.partner), 'medical');
    });
  });

  testWidgets('a rider number in the Pharmacy app is signed out with a note to use the Rider app', (tester) async {
    final api = FakePartnerApi(role: 'partner');
    final container = ProviderContainer(overrides: [
      partnerApiProvider.overrideWithValue(api),
      partnerAppKindProvider.overrideWithValue(PartnerAppKind.pharmacy),
      sampleDataProvider.overrideWith((ref) => true),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MaterialApp(home: PartnerHome())));
    await _settle(tester);
    expect(find.byType(PharmacyHome), findsNothing);
    expect(container.read(partnerSignInNoticeProvider), 'This number is a rider account — use the SarvaMed Rider app');
    expect(api.calls, isNot(contains('POST /devices')));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a store number in the Pharmacy app opens the pharmacy screens', (tester) async {
    final container = ProviderContainer(overrides: [
      partnerApiProvider.overrideWithValue(FakePartnerApi(role: 'medical')),
      partnerAppKindProvider.overrideWithValue(PartnerAppKind.pharmacy),
      sampleDataProvider.overrideWith((ref) => true),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MaterialApp(home: PartnerHome())));
    await _settle(tester);
    expect(find.byType(PharmacyHome), findsOneWidget);
    expect(container.read(partnerSignInNoticeProvider), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
