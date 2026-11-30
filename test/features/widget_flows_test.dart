import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/app.dart';
import 'package:sarvamed/features/auth/auth_controller.dart';
import 'package:sarvamed/features/auth/fake_auth_repository.dart';
import 'package:sarvamed/features/home/home_data.dart';

Widget _app() => ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(delay: Duration.zero)),
        homeRepositoryProvider.overrideWithValue(FakeHomeRepository(delay: Duration.zero)),
      ],
      child: const SarvaMedApp(),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 14; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _t(String s) => find.textContaining(s, findRichText: true);

Future<void> _toLogin(WidgetTester tester) async {
  await tester.pumpWidget(_app());
  await _settle(tester);
  expect(_t('Care for everyone you love'), findsOneWidget);
  await tester.pump(const Duration(seconds: 6));
  await _settle(tester);
  expect(_t('Snap your prescription'), findsOneWidget);
}

void main() {

  testWidgets('splash leads to the sign-in carousel', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _toLogin(tester);
    expect(_t('Get OTP'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sign-in rejects a short number', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _toLogin(tester);
    await tester.enterText(find.byType(TextField).last, '12345');
    await tester.tap(_t('Get OTP'));
    await _settle(tester);
    expect(_t('Enter the code'), findsNothing);
    expect(_t('valid 10-digit'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('full sign-in goes through the code to the success screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _toLogin(tester);
    await tester.enterText(find.byType(TextField).last, '9876543210');
    await tester.tap(_t('Get OTP'));
    await _wait(tester);
    expect(_t('Enter the code'), findsOneWidget);
    expect(_t('+91 98765 43210'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '123456');
    await _settle(tester);
    await tester.tap(_t('Verify and continue'));
    await _settle(tester);
    expect(_t('all set'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('wrong code shows a friendly error', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _toLogin(tester);
    await tester.enterText(find.byType(TextField).last, '9876543210');
    await tester.tap(_t('Get OTP'));
    await _wait(tester);
    await tester.enterText(find.byType(TextField).last, '000000');
    await _settle(tester);
    await tester.tap(_t('Verify and continue'));
    await _settle(tester);
    expect(_t('That code isn'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpWidget(const SizedBox());
  });
}

