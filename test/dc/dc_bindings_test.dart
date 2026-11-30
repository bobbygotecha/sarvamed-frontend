import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/dc/dc_bindings.dart';
import 'package:sarvamed/dc/dc_node.dart';
import 'package:sarvamed/dc/dc_screen.dart';

Future<void> _settle(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  await t.pump(const Duration(milliseconds: 50));
  await t.pump(const Duration(milliseconds: 50));
}

Widget _app(String name) => ProviderScope(
      child: MaterialApp(home: Scaffold(body: DcScreen(key: ValueKey(name), name: name))),
    );

void main() {
  testWidgets('Orders lists what the API returns, and a new order shows up', (tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app('Orders'));
    await _settle(tester);
    expect(find.textContaining('#SM-471120', findRichText: true), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.byType(DcScreen)));
    final api = container.read(apiClientProvider);
    await tester.runAsync(() => api.send('POST', '/orders/SM-471120/cancel'));
    dcDataVersion.value++;
    await _settle(tester);
    expect(find.textContaining('Cancelled', findRichText: true), findsWidgets);
  });

  testWidgets('wallet top-up changes the balance on screen', (tester) async {
    await tester.pumpWidget(_app('Wallet'));
    await _settle(tester);
    expect(find.textContaining('₹420', findRichText: true), findsWidgets);
    final container = ProviderScope.containerOf(tester.element(find.byType(DcScreen)));
    await tester.runAsync(() => container.read(apiClientProvider).send('POST', '/wallet/topup', body: {'amount': '500'}));
    dcDataVersion.value++;
    await _settle(tester);
    expect(find.textContaining('₹920', findRichText: true), findsWidgets);
  });

  testWidgets('cart to paying to placed creates an order that Orders then lists', (tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app('Orders'));
    await _settle(tester);
    final ctx = tester.element(find.byType(DcScreen));
    final api = ProviderScope.containerOf(ctx).read(apiClientProvider);
    final dummy = DcNode.fromJson({'t': 'div'});
    await tester.runAsync(() async {
      await dcBindHref(DcCtx(ctx, 'RxCart', dummy, api), 'RxPaying.dc.html');
      await dcBindHref(DcCtx(ctx, 'RxPaying', dummy, api), 'RxPlaced.dc.html');
    });
    expect(dcLastOrderId, isNotNull);
    dcDataVersion.value++;
    await _settle(tester);
    expect(find.textContaining('#$dcLastOrderId', findRichText: true), findsWidgets);
    expect(find.textContaining('ACTIVE · 2', findRichText: true), findsOneWidget);
  });

  testWidgets('wallet history lists top-ups and notifications can be read', (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app('Wallet'));
    await _settle(tester);
    expect(find.textContaining('Welcome bonus', findRichText: true), findsOneWidget);
    final ctx = tester.element(find.byType(DcScreen));
    final api = ProviderScope.containerOf(ctx).read(apiClientProvider);
    await tester.runAsync(() => api.send('POST', '/wallet/topup', body: {'amount': '500'}));
    dcDataVersion.value++;
    await _settle(tester);
    expect(find.textContaining('+ ₹500', findRichText: true), findsOneWidget);
    expect(find.textContaining('9 entries', findRichText: true), findsOneWidget);

    await tester.pumpWidget(_app('Notifications'));
    await _settle(tester);
    expect(find.textContaining('3 unread', findRichText: true), findsOneWidget);
    final c2 = tester.element(find.byType(DcScreen));
    final api2 = ProviderScope.containerOf(c2).read(apiClientProvider);
    await tester.runAsync(() => api2.send('POST', '/notifications/read-all'));
    dcDataVersion.value++;
    await _settle(tester);
    expect(find.textContaining('All caught up', findRichText: true), findsOneWidget);
  });

  testWidgets('wallet switch flips the checkout line and the order flag', (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.reset();
      dcUseWallet = true;
    });
    dcUseWallet = true;
    await tester.pumpWidget(_app('Wallet'));
    await _settle(tester);
    expect(find.textContaining('Your wallet stays untouched', findRichText: true), findsNothing);
    await tester.tap(find.textContaining('Use wallet at checkout', findRichText: true).first);
    await _settle(tester);
    expect(dcUseWallet, isFalse);
    expect(find.textContaining('Your wallet stays untouched', findRichText: true), findsOneWidget);
    await tester.tap(find.textContaining('Use wallet at checkout', findRichText: true).first);
    await _settle(tester);
    expect(dcUseWallet, isTrue);
    expect(find.textContaining('comes off your next order', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // let the toast timers finish
  });
}
