import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/kit/kit.dart';
import 'package:sarvamed/native/registry.dart';

import '../helpers.dart';

/// Pixel checks for key screens at phone size. A change that moves pixels
/// fails here; if it was meant, refresh the images by pushing a commit whose
/// message contains "[update goldens]" and copying them from the ci-shots
/// branch (goldens/) into test/golden/goldens/.
const _screens = [
  'Home',
  'Orders',
  'FamilyHub',
  'Records',
  'Account',
  'DoseTracker',
  'Addresses',
  'RxReview',
  'RxCart',
  'Wallet',
  'AnimLogin',
  'Analysis',
];

void main() {
  setUpAll(() async {
    await loadAppFonts();
    clock = () => DateTime(2026, 11, 26, 18, 30);
  });

  for (final name in _screens) {
    final file = File('test/golden/goldens/$name.png');
    testWidgets('$name looks as approved', skip: !file.existsSync() && !autoUpdateGoldenFiles, (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(FakeApi())],
        child: MaterialApp(debugShowCheckedModeBanner: false, home: Builder(builder: (c) => nativeScreens[name]!(c))),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      tester.takeException();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
