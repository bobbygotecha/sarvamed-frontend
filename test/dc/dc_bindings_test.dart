import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/dc/dc_bindings.dart';
import 'package:sarvamed/dc/dc_screen.dart';

Widget _app(String name) => ProviderScope(
      child: MaterialApp(home: Scaffold(body: DcScreen(name: name))),
    );

void main() {
  testWidgets('Orders lists what the API returns, and a new order shows up', (tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app('Orders'));
    await tester.pumpAndSettle();
    expect(find.textContaining('#SM-471120', findRichText: true), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.byType(DcScreen)));
    final api = container.read(apiClientProvider);
    await api.send('POST', '/orders/xx/cancel').catchError((_) => null);
    await api.send('POST', '/orders/SM-471120/cancel');
    dcDataVersion.value++;
    await tester.pumpAndSettle();
    expect(find.textContaining('Cancelled', findRichText: true), findsWidgets);
  });

  testWidgets('wallet top-up changes the balance on screen', (tester) async {
    await tester.pumpWidget(_app('Wallet'));
    await tester.pumpAndSettle();
    expect(find.textContaining('₹420', findRichText: true), findsWidgets);
    final container = ProviderScope.containerOf(tester.element(find.byType(DcScreen)));
    await container.read(apiClientProvider).send('POST', '/wallet/topup', body: {'amount': '500'});
    dcDataVersion.value++;
    await tester.pumpAndSettle();
    expect(find.textContaining('₹920', findRichText: true), findsWidgets);
  });
}
