import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/app.dart';
import 'package:sarvamed/features/auth/auth_controller.dart';
import 'package:sarvamed/features/auth/fake_auth_repository.dart';
import 'package:sarvamed/features/home/home_data.dart';

Widget _app() => ProviderScope(
      overrides: [
        authRepositoryProvider
            .overrideWithValue(FakeAuthRepository(delay: Duration.zero)),
        homeRepositoryProvider
            .overrideWithValue(FakeHomeRepository(delay: Duration.zero)),
      ],
      child: const SarvaMedApp(),
    );

void main() {
  // Swara bobs forever, so run with reduced motion to let pumpAndSettle finish.
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher
        .clearAccessibilityFeaturesTestValue();
  });

  testWidgets('first launch: splash leads to the walkthrough', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Snap your prescription'), findsOneWidget);
    expect(find.byKey(const Key('skipButton')), findsOneWidget);
  });

  testWidgets('walkthrough Skip goes to sign-in', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('skipButton')));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to SarvaMed'), findsOneWidget);
  });

  testWidgets('sign-in rejects a short number', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('skipButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('mobileField')), '12345');
    await tester.tap(find.text('Send code'));
    await tester.pump();
    expect(find.text('Enter a 10-digit mobile number.'), findsOneWidget);
  });

  testWidgets('full sign-in reaches Home with the sample code', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('skipButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('mobileField')), '9876543210');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the code'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('otpField')), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Finish setting up'), findsOneWidget);
    expect(find.text('Your family'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
  });

  testWidgets('wrong code shows a friendly error', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('skipButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('mobileField')), '9876543210');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otpField')), '000000');
    await tester.pumpAndSettle();
    expect(find.text("That code isn't right. Please try again."), findsOneWidget);
  });
}
