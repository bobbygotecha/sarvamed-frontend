import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/kit/kit.dart';
import 'package:sarvamed/native/registry.dart';

import '../helpers.dart';

/// The main screens at the largest text size the app allows (160%, see
/// lib/app.dart) on a small phone: nothing may overflow.
const _screens = [
  'Home',
  'Orders',
  'FamilyHub',
  'Records',
  'Account',
  'RxCart',
  'Addresses',
  'DoseTracker',
  'Wallet',
  'Notifications',
];

void main() {
  setUpAll(() async {
    await loadAppFonts();
    clock = () => DateTime(2026, 11, 26, 18, 30);
  });

  for (final name in _screens) {
    testWidgets('$name fits at 160% text', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(FakeApi())],
        child: MaterialApp(debugShowCheckedModeBanner: false, home: Builder(builder: (c) => nativeScreens[name]!(c))),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.platformDispatcher.textScaleFactor, 1.6);
      // Any overflow is reported by the test framework, with the widget that overflowed.
      await tester.pumpWidget(const SizedBox());
    });
  }
}
