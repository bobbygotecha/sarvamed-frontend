import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/api_client.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/live_config.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/data/order.dart';
import 'package:sarvamed/native/data/rx_read.dart';
import 'package:sarvamed/native/screens/swara_sheet.dart';

/// Answers only what the Swara sheet asks; everything else fails.
class _Stub extends ApiClient {
  _Stub(this.reply);
  final Object? Function(String body) reply;
  final calls = <String>[];

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    calls.add('$method $path');
    if (path == '/app/config') {
      return {
        'features': {'swara': true}
      };
    }
    if (method == 'POST' && path == '/swara/conversations') return {'id': 'cv1'};
    if (method == 'POST' && path == '/swara/conversations/cv1/messages') return reply('${(body as Map)['text']}');
    if (method == 'POST' && path.startsWith('/swara/messages/')) return null;
    if (method == 'GET' && path == '/swara/conversations') {
      return {
        'items': [
          {'id': 'cv0', 'title': 'Fever since morning', 'updatedAt': '2026-12-20T10:00:00Z'}
        ]
      };
    }
    throw const ApiException('not_found', status: 404);
  }
}

void main() {
  Future<_Stub> open(WidgetTester tester, Object? Function(String) reply) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Stub(reply);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sampleDataProvider.overrideWith((ref) => false),
        apiClientProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        home: Consumer(builder: (c, ref, _) {
          ref.watch(liveConfigProvider); // as the app's shell does
          return Scaffold(body: Center(child: TextButton(onPressed: () => showSwaraSheet(c, firstName: ''), child: const Text('open'))));
        }),
      ),
    ));
    // Let the live config arrive (Swara is on).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    return api;
  }

  Future<void> ask(WidgetTester tester, String q) async {
    await tester.tap(find.text(q));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('live: no canned answers; the server reply, its buttons and thumbs show', (tester) async {
    final api = await open(
        tester,
        (q) => {
              'conversationId': 'cv1',
              'reply': {
                'id': 41,
                'role': 'assistant',
                'text': 'Your order is being packed.',
                'actions': [
                  {'type': 'track_order', 'label': 'Track order', 'link': 'sarvamed://order/abc'}
                ],
              },
            });
    // Sample questions about made-up people never show against the server.
    expect(find.text('When is Papa’s next dose?'), findsNothing);
    await ask(tester, 'Where is my order?');
    expect(find.text('Your order is being packed.'), findsOneWidget);
    expect(find.text('Track order'), findsOneWidget);
    expect(find.textContaining('Papa'), findsNothing);
    expect(api.calls, contains('POST /swara/conversations/cv1/messages'));
    await tester.tap(find.byIcon(CupertinoIcons.hand_thumbsup));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    expect(api.calls, contains('POST /swara/messages/41/feedback'));
  });

  testWidgets('live: an emergency reply is a red card with Call 108', (tester) async {
    await open(tester, (q) => {'id': 7, 'role': 'assistant', 'text': 'Please get help now.', 'emergency': true, 'actions': []});
    await ask(tester, 'Where is my order?');
    expect(find.text('This may be an emergency'), findsOneWidget);
    expect(find.text('Call 108'), findsOneWidget);
  });

  testWidgets('live: the daily limit and Swara being away are said kindly', (tester) async {
    await open(tester, (q) => throw const ApiException('assistant_rate_limited', status: 429));
    await ask(tester, 'Where is my order?');
    expect(find.text('You’ve reached today’s limit for Swara. You can ask again tomorrow.'), findsOneWidget);
  });

  testWidgets('live: past chats list', (tester) async {
    await open(tester, (q) => null);
    await tester.tap(find.byIcon(CupertinoIcons.clock));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Fever since morning'), findsOneWidget);
  });

  group('prescription read on an order', () {
    test('doctor, date and medicines come from the order', () {
      final o = OrderInfo.fromJson({
        'publicId': 'o1',
        'status': 'uploaded',
        'prescriptionRead': {
          'status': 'done',
          'doctorName': 'Dr. A. Mehta',
          'date': '12/08/2026',
          'medicines': [
            {'name': 'Paracetamol', 'strength': '500mg', 'frequency': 'twice a day'}
          ],
        },
      });
      final r = o.prescriptionRead!;
      expect(r.doctorName, 'Dr. A. Mehta');
      expect(r.date, DateTime(2026, 8, 12));
      expect(r.medicines.single.label, 'Paracetamol 500mg');
      expect(OrderInfo.fromJson({'publicId': 'o2', 'status': 'uploaded', 'prescriptionRead': null}).prescriptionRead, isNull);
    });

    test('dates as prescriptions write them', () {
      expect(readDate('2026-08-12'), DateTime(2026, 8, 12));
      expect(readDate('12-08-26'), DateTime(2026, 8, 12));
      expect(readDate('31/13/2026'), isNull);
      expect(readDate(''), isNull);
    });
  });

  test('a live order opens where it stands', () {
    expect(orderScreen('uploaded'), 'RxVerify');
    expect(orderScreen('quoted'), 'RxQuote');
    expect(orderScreen('packed'), 'RxTrack');
    expect(orderScreen('out_for_delivery'), 'OrderDetail');
    expect(orderScreen('delivered'), 'OrderDetail');
  });
}
