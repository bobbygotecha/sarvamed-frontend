import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sarvamed/core/api/api_client.dart';
import 'package:sarvamed/core/api/http_api.dart' show parseServerEvents;
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/device/push.dart';
import 'package:sarvamed/core/live_config.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/data/app_events.dart';
import 'package:sarvamed/native/data/app_link.dart';
import 'package:sarvamed/native/data/lab_results.dart';
import 'package:sarvamed/native/data/order.dart';
import 'package:sarvamed/native/data/records.dart';
import 'package:sarvamed/native/data/session.dart';
import 'package:sarvamed/native/push_links.dart' show ReportReadyBanners;
import 'package:sarvamed/native/registry.dart';
import 'package:sarvamed/native/screens/record_viewer.dart';

import '../helpers.dart';

typedef _Handler = Object? Function(Map<String, Object?>? query, Object? body);

/// A fake server that answers only the routes a test gives it.
class _Api extends ApiClient {
  _Api(this.routes);
  final Map<String, _Handler> routes;
  final calls = <String>[];

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    calls.add('$method $path');
    final h = routes['$method $path'];
    if (h == null) throw const ApiException('not_found', status: 404);
    return h(query, body);
  }
}

const _asha = {'id': 7, 'name': 'Asha Mehta', 'relation': 'self', 'gender': 'female', 'dateOfBirth': '1980-04-02'};

final _insights = <String, Object?>{
  'latest': null,
  'insights': [],
  'bodySystems': [
    {
      'key': 'heart',
      'label': 'Heart and cholesterol',
      'status': 'alert',
      'summary': 'LDL is above the lab’s range',
      'findings': [
        {'kind': 'ldl', 'name': 'LDL cholesterol', 'value': 190, 'unit': 'mg/dL', 'refHigh': 100, 'flag': 'high'},
      ],
    },
  ],
  'trends': [
    {
      'kind': 'ldl',
      'name': 'LDL cholesterol',
      'unit': 'mg/dL',
      'points': [
        {'at': '2026-06-01T00:00:00Z', 'value': 150, 'recordId': 'r1'},
        {'at': '2026-12-01T00:00:00Z', 'value': 190, 'recordId': 'r9'},
      ],
      'direction': 'up',
      'flagLatest': 'high',
    },
  ],
  'latestReport': {'recordId': 'r9', 'title': 'Blood test', 'labName': 'City Lab', 'date': '2026-12-20'},
  'summary': {'text': 'Most results are in range.', 'language': 'en'},
};

Map<String, _Handler> _routes([Map<String, _Handler> extra = const {}]) => {
      'GET /app/config': (_, __) => {
            'features': {'healthInsights': true, 'cashOnDelivery': true, 'onlinePayments': true, 'swara': false},
            'support': {'phone': '+911800000000'},
          },
      'GET /family-members': (_, __) => [_asha],
      'GET /family-members/7': (_, __) => _asha,
      'GET /family-members/7/insights': (_, __) => _insights,
      'GET /records': (_, __) => {
            'items': [
              {'id': 'r9', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Blood test', 'recordDate': '2026-12-20', 'analysisStatus': 'pending'},
            ],
          },
      ...extra,
    };

Future<_Api> _open(WidgetTester tester, String screen, Map<String, _Handler> routes, {bool banners = false}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  addTearDown(tester.view.reset);
  final api = _Api(routes);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sampleDataProvider.overrideWith((ref) => false),
      apiClientProvider.overrideWithValue(api),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Consumer(builder: (c, ref, _) {
        ref.watch(liveConfigProvider);
        final s = nativeScreens[screen]!(c);
        return banners ? ReportReadyBanners(child: s) : s;
      }),
    ),
  ));
  await _settle(tester);
  return api;
}

Future<void> _settle(WidgetTester tester, {int times = 6}) async {
  for (var i = 0; i < times; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 7));
}

HealthRecord _report({bool read = false}) => HealthRecord(
    id: 'r9',
    memberId: 7,
    kind: RecordKind.report,
    title: 'Blood test',
    summary: '',
    date: DateTime(2026, 12, 20),
    source: 'upload',
    hasResults: read,
    analysisStatus: read ? 'done' : 'pending');

/// The three pages of a lab report, out of order as a server might send them.
const _threePages = [
  {'page': 2, 'url': 'https://files.test/r9/2', 'contentType': 'application/pdf', 'fileName': 'page-2.pdf'},
  {'page': 1, 'url': 'https://files.test/r9/1', 'contentType': 'application/pdf'},
  {'page': 3, 'url': 'https://files.test/r9/3.pdf'},
];

void main() {
  setUpAll(() async {
    await loadAppFonts();
  });
  setUp(() {
    analysisMemberId = 7;
    viewedRecord = null;
    awaitedReports.clear();
    readingScreenWaiting = false;
    analysisPollDelay = const Duration(milliseconds: 20);
    analysisWaitLimit = const Duration(seconds: 15);
  });

  group('all pages of a record', () {
    test('pages come in page order, PDFs known by their type', () {
      final pages = recordPagesFrom([
        ..._threePages,
        {'page': 4, 'url': 'https://files.test/r9/4', 'contentType': 'image/png'},
      ]);
      expect([for (final p in pages) p.page], [1, 2, 3, 4]);
      expect([for (final p in pages) p.pdf], [true, true, true, false]);
      expect(pages[3].mime, 'image/png');
      expect(pages[3].ext, 'png');
    });

    test('Share sends every page', () async {
      final pages = recordPagesFrom([
        {'page': 1, 'url': 'https://files.test/1', 'contentType': 'image/jpeg'},
        {'page': 2, 'url': 'https://files.test/2', 'contentType': 'image/png'},
        {'page': 3, 'url': 'https://files.test/3', 'contentType': 'application/pdf'},
      ]);
      final got = <String>[];
      final files = await recordShareFiles(_report(), pages, get: (u) async {
        got.add('$u');
        return http.Response.bytes(Uint8List.fromList([1, 2, 3]), 200);
      });
      expect(got, ['https://files.test/1', 'https://files.test/2', 'https://files.test/3']);
      expect([for (final f in files) f.name], ['Blood-test-1.jpg', 'Blood-test-2.png', 'Blood-test-3.pdf']);
      expect([for (final f in files) f.mime], ['image/jpeg', 'image/png', 'application/pdf']);
    });

    testWidgets('three pages: a page picker, each page in turn', (tester) async {
      viewedRecord = _report(read: true);
      final api = await _open(tester, 'RecordViewer', _routes({'GET /records/r9/files': (_, __) => {
            'url': 'https://files.test/r9/1',
            'contentType': 'application/pdf',
            'expiresIn': 300,
            'pages': _threePages,
          }}));
      expect(api.calls, contains('GET /records/r9/files'));
      expect(find.text('3 pages'), findsOneWidget);
      for (final n in [1, 2, 3]) {
        expect(find.byKey(ValueKey('page-chip-$n')), findsOneWidget);
      }
      expect(find.text('Page 1 of 3'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('page-chip-3')));
      await _settle(tester, times: 2);
      expect(find.text('Page 3 of 3'), findsOneWidget);
      expect(find.text('Page 1 of 3'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('page-chip-2')));
      await _settle(tester, times: 2);
      expect(find.text('Page 2 of 3'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('one page: no picker', (tester) async {
      viewedRecord = _report(read: true);
      await _open(
          tester,
          'RecordViewer',
          _routes({
            'GET /records/r9/files': (_, __) => {
                  'files': [_threePages.first],
                },
          }));
      expect(find.byKey(const ValueKey('page-chip-1')), findsNothing);
      expect(find.text('PDF document'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('an older server’s single url still shows', (tester) async {
      viewedRecord = _report(read: true);
      await _open(tester, 'RecordViewer', _routes({'GET /records/r9/files': (_, __) => {'url': 'https://files.test/r9.pdf'}}));
      expect(find.text('PDF document'), findsOneWidget);
      await _close(tester);
    });
  });

  group('live updates', () {
    test('server-sent events are read', () async {
      final text = Stream.fromIterable([
        ': ping\n\n',
        'id: 41\nevent: record.analysed\ndata: {"recordId":"r9",',
        '"familyMemberId":7,"status":"done"}\n\n',
        'data: {"type":"order.updated","id":"SM-1"}\n\n',
      ]);
      final got = await parseServerEvents(text).toList();
      expect(got.length, 2);
      expect(got[0].event, 'record.analysed');
      expect(got[0].id, '41');
      final ev = AppEvent.fromServer(got[0])!;
      expect(ev.type, recordAnalysed);
      expect(ev.str('recordId'), 'r9');
      expect(ev.str('familyMemberId'), '7');
      expect(AppEvent.fromServer(got[1])!.type, 'order.updated');
      expect(jsonDecode(got[1].data)['id'], 'SM-1');
    });
  });

  group('report ready', () {
    setUp(() {
      analysingRecordIds = ['r9'];
      analysingTitle = 'Blood test';
      analysingWho = 'Asha';
      analysingForce = false;
      viewedRecord = _report();
    });

    testWidgets('the event before the time is up opens the analysis', (tester) async {
      analysisPollDelay = const Duration(seconds: 5); // the polling is still waiting
      await _open(tester, 'Analysing', _routes({'GET /records/r9': (_, __) => {'id': 'r9', 'analysisStatus': 'pending'}}));
      expect(find.text('Reading your report…'), findsOneWidget);
      expect(readingScreenWaiting, isTrue);
      appEventBus.add(const AppEvent(recordAnalysed, {'recordId': 'r9', 'familyMemberId': 7, 'status': 'done'}));
      await _settle(tester, times: 8);
      expect(find.textContaining('Most results are in range'), findsWidgets);
      expect(awaitedReports, isEmpty);
      expect(find.text('Your report is ready'), findsNothing);
      await _close(tester);
    });

    testWidgets('no result in time: "we’ll let you know", then a banner with View', (tester) async {
      analysisPollDelay = const Duration(seconds: 5);
      analysisWaitLimit = const Duration(milliseconds: 400);
      final api = await _open(
          tester,
          'Analysing',
          _routes({
            'GET /records/r9': (_, __) => {'id': 'r9', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Blood test', 'analysisStatus': 'pending'},
          }),
          banners: true);
      await _settle(tester, times: 4);
      expect(find.text('We’ll let you know when it’s ready'), findsOneWidget);
      expect(find.text('Go to Records'), findsOneWidget);
      expect(find.textContaining('couldn’t read'), findsNothing);
      expect(awaitedReports, contains('r9'));
      expect(readingScreenWaiting, isFalse);

      // Read later, while the app is open.
      api.routes['GET /records/r9'] =
          (_, __) => {'id': 'r9', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Blood test', 'analysisStatus': 'done', 'hasResults': true};
      final before = api.calls.where((c) => c == 'GET /records').length;
      appEventBus.add(const AppEvent(recordAnalysed, {'recordId': 'r9', 'familyMemberId': 7, 'status': 'done'}));
      await _settle(tester, times: 2);
      expect(find.text('Your report is ready'), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
      expect(awaitedReports, isEmpty);
      await tester.tap(find.text('View'));
      await _settle(tester, times: 8);
      expect(api.calls, contains('GET /records/r9'));
      expect(find.textContaining('Most results are in range'), findsWidgets);
      expect(api.calls.where((c) => c == 'GET /records').length, greaterThanOrEqualTo(before));
      await _close(tester);
    });

    testWidgets('an event for a report nobody is waiting for brings no banner', (tester) async {
      await _open(tester, 'Analysis', _routes(), banners: true);
      appEventBus.add(const AppEvent(recordAnalysed, {'recordId': 'r5', 'familyMemberId': 7, 'status': 'done'}));
      await _settle(tester, times: 2);
      expect(find.text('Your report is ready'), findsNothing);
      await _close(tester);
    });
  });

  group('report links', () {
    Future<String?> resolve(WidgetTester tester, String link, Map<String, _Handler> routes) async {
      String? got;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sampleDataProvider.overrideWith((ref) => false),
          apiClientProvider.overrideWithValue(_Api(routes)),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (c, ref, _) => TextButton(
              onPressed: () async => got = await resolveAppLink(c, ref, link: link, type: recordAnalysed),
              child: const Text('go'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await _settle(tester, times: 2);
      return got;
    }

    final read = {'id': 'r9', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Blood test', 'analysisStatus': 'done', 'hasResults': true};
    final unclear = {'id': 'r9', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Blood test', 'analysisStatus': 'unclear'};

    testWidgets('records/{id}/analysis opens the analysis', (tester) async {
      analysisMemberId = 2;
      expect(await resolve(tester, 'sarvamed://records/r9/analysis', {'GET /records/r9': (_, __) => read}), 'Analysis');
      expect(viewedRecord?.id, 'r9');
      expect(analysisMemberId, 7);
    });

    testWidgets('records/{id} opens the record', (tester) async {
      expect(await resolve(tester, 'sarvamed://records/r9', {'GET /records/r9': (_, __) => unclear}), 'RecordViewer');
      expect(viewedRecord?.analysisStatus, 'unclear');
      // an analysis link for a report not read: its file
      expect(await resolve(tester, 'sarvamed://records/r9/analysis', {'GET /records/r9': (_, __) => unclear}), 'RecordViewer');
      // gone: the list
      expect(await resolve(tester, 'sarvamed://records/r9', {}), 'Records');
    });

    test('a push for a read report carries its link', () {
      expect(PushTap.fromData({'type': 'record.analysed', 'recordId': 'r9', 'status': 'done'})!.link, 'sarvamed://records/r9/analysis');
      expect(PushTap.fromData({'type': 'record.analysed', 'recordId': 'r9', 'status': 'failed'})!.link, 'sarvamed://records/r9');
      expect(PushTap.fromData({'type': 'record.analysed', 'deeplink': 'sarvamed://records/r9/analysis'})!.link, 'sarvamed://records/r9/analysis');
      expect(recordAnalysedLink('r9', 'unclear'), 'sarvamed://records/r9');
    });

    testWidgets('the notifications list opens a report link', (tester) async {
      final api = await _open(
          tester,
          'Notifications',
          _routes({
            'GET /notifications': (_, __) => {
                  'items': [
                    {
                      'id': 3,
                      'kind': 'record.analysed',
                      'title': 'Your report is ready',
                      'body': 'Blood test for Asha',
                      'deeplink': 'sarvamed://records/r9/analysis',
                      'createdAt': DateTime.now().toUtc().toIso8601String(),
                      'read': false,
                    },
                  ],
                },
            'POST /notifications/3/read': (_, __) => null,
            'GET /records/r9': (_, __) => read,
          }));
      await tester.tap(find.text('Your report is ready'));
      await _settle(tester, times: 8);
      expect(api.calls, contains('GET /records/r9'));
      expect(find.textContaining('Most results are in range'), findsWidgets);
      await _close(tester);
    });
  });

  group('cash on delivery rules', () {
    test('the reason lines', () {
      expect(CashRule.of({'cashAllowed': false, 'cashNotAllowedReason': 'pincode'}).line, 'Cash on delivery isn’t available at this pincode');
      expect(CashRule.of({'cashAllowed': false, 'cashNotAllowedReason': 'disabled'}).line, 'Cash on delivery isn’t available right now');
      expect(CashRule.of({'cashAllowed': false}).line, 'Cash on delivery isn’t available right now');
      expect(CashRule.of({}).allowed, isNull);
      final e = CashRule.fromError(const ApiException('cash_not_allowed', status: 409, details: {'reason': 'order_value', 'limit': 300000}))!;
      expect(e.refused, isTrue);
      expect(e.line, 'Cash on delivery isn’t available for orders above ₹3,000');
      expect(CashRule.fromError(const ApiException('not_serviceable', status: 422)), isNull);
    });

    Map<String, _Handler> cart({Map<String, Object?> extra = const {}}) => _routes({
          'GET /cart': (_, __) => {
                'items': [
                  {'medicineId': 1, 'name': 'Paracetamol 650', 'qty': 1, 'price': '30.00', 'mrp': '32.00', 'lineTotal': '30.00', 'inStock': true},
                ],
                'subtotal': '30.00',
                'deliveryFee': '0.00',
                'total': '30.00',
                ...extra,
              },
          'GET /addresses': (_, __) => [
                {'id': 1, 'label': 'home', 'name': 'Asha', 'addressLine': '12 MG Road', 'city': 'Pune', 'pincode': '411001', 'isDefault': true},
              ],
          'GET /serviceability': (_, __) => {'serviceable': true, 'codAvailable': true},
        });

    testWidgets('cart: cash not allowed is hidden, with the reason', (tester) async {
      await _open(tester, 'RxCart', cart(extra: {'cashAllowed': false, 'cashNotAllowedReason': 'pincode'}));
      expect(find.text('Cash on delivery isn’t available at this pincode'), findsOneWidget);
      expect(find.text('UPI / card'), findsOneWidget);
      expect(find.text('Pay'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('cart: no field, cash as today', (tester) async {
      await _open(tester, 'RxCart', cart());
      expect(find.byKey(const ValueKey('cash-not-allowed')), findsNothing);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Place order'), findsOneWidget);
      await _close(tester);
    });

    Map<String, Object?> order({List<String> actions = const ['approve'], Map<String, Object?> extra = const {}}) => {
          'publicId': 'SM-9',
          'kind': 'prescription_upload',
          'status': 'quoted',
          'items': [
            {'id': 1, 'medicineName': 'Paracetamol 650', 'qty': 1, 'price': '30.00', 'lineTotal': '30.00', 'status': 'available'},
          ],
          'amounts': {'subtotal': '30.00', 'deliveryFee': '0.00', 'total': '30.00'},
          'allowedActions': actions,
          'paymentMethod': 'online',
          'deliveryAddress': {'addressLine': '12 MG Road', 'city': 'Pune', 'pincode': '411001'},
          ...extra,
        };

    testWidgets('quote: a 409 cash_not_allowed switches to online and says why', (tester) async {
      lastOrderId = 'SM-9';
      final api = await _open(
          tester,
          'RxQuote',
          _routes({
            'GET /orders/SM-9': (_, __) => order(extra: {'cashAllowed': true}),
            'GET /serviceability': (_, __) => {'serviceable': true, 'codAvailable': true},
            'POST /orders/SM-9/approve': (_, __) =>
                throw const ApiException('cash_not_allowed', status: 409, details: {'reason': 'order_value', 'limit': 2500}),
          }));
      expect(find.text('Cash'), findsOneWidget);
      await tester.tap(find.text('Approve'));
      await _settle(tester, times: 3);
      expect(api.calls, contains('POST /orders/SM-9/approve'));
      expect(find.text('Cash on delivery isn’t available for orders above ₹25'), findsWidgets);
      expect(find.text('UPI / card'), findsOneWidget);
      expect(find.text('Approve and pay'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('failed payment: no "pay cash instead" when cash isn’t allowed', (tester) async {
      payOrderId = 'SM-9';
      await _open(
          tester,
          'PaymentFailed',
          _routes({
            'GET /orders/SM-9': (_, __) =>
                order(actions: ['pay', 'pay_cash'], extra: {'status': 'approved', 'cashAllowed': false, 'cashNotAllowedReason': 'disabled'}),
            'GET /serviceability': (_, __) => {'serviceable': true, 'codAvailable': true},
          }));
      expect(find.text('Pay cash on delivery instead'), findsNothing);
      expect(find.text('Cash on delivery isn’t available right now'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('failed payment: cash still offered when the field is absent', (tester) async {
      payOrderId = 'SM-9';
      await _open(
          tester,
          'PaymentFailed',
          _routes({
            'GET /orders/SM-9': (_, __) => order(actions: ['pay', 'pay_cash'], extra: {'status': 'approved'}),
            'GET /serviceability': (_, __) => {'serviceable': true, 'codAvailable': true},
          }));
      expect(find.text('Pay cash on delivery instead'), findsOneWidget);
      await _close(tester);
    });
  });
}
