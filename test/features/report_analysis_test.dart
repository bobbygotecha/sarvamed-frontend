import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/api_client.dart';
import 'package:sarvamed/core/data/api_exception.dart';
import 'package:sarvamed/core/data/key_value_store.dart';
import 'package:sarvamed/core/i18n.dart';
import 'package:sarvamed/core/live_config.dart';
import 'package:sarvamed/core/providers.dart';
import 'package:sarvamed/native/data/lab_results.dart';
import 'package:sarvamed/native/data/records.dart';
import 'package:sarvamed/native/data/session.dart';
import 'package:sarvamed/native/kit/kit.dart';
import 'package:sarvamed/native/registry.dart';
import 'package:sarvamed/native/screens/insights_card.dart';

import '../helpers.dart';

typedef _Handler = Object? Function(Map<String, Object?>? query, Object? body);

/// A fake server that answers only the routes a test gives it.
class _Api extends ApiClient {
  _Api(this.routes);
  final Map<String, _Handler> routes;
  final calls = <String>[];

  @override
  Future<Object?> send(String method, String path, {Map<String, Object?>? query, Object? body}) async {
    final q = query == null || query.isEmpty ? '' : '?${query.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    calls.add('$method $path$q');
    final h = routes['$method $path'];
    if (h == null) throw const ApiException('not_found', status: 404);
    return h(query, body);
  }
}

const _asha = {'id': 7, 'name': 'Asha Mehta', 'relation': 'self', 'gender': 'female', 'dateOfBirth': '1980-04-02'};

final _insights = <String, Object?>{
  'latest': null,
  'insights': [
    {'kind': 'ldl', 'severity': 'alert', 'title': 'LDL cholesterol is above the lab’s range', 'body': 'Talk to your doctor.'},
  ],
  'note': 'Not medical advice.',
  'bodySystems': [
    {
      'key': 'heart',
      'label': 'Heart and cholesterol',
      'status': 'alert',
      'summary': 'LDL is well above the lab’s range',
      'findings': [
        {'kind': 'ldl', 'name': 'LDL cholesterol', 'value': 190, 'unit': 'mg/dL', 'refHigh': 100, 'flag': 'high'},
        {'kind': 'hdl', 'name': 'HDL cholesterol', 'value': 52, 'unit': 'mg/dL', 'refLow': 40, 'flag': 'normal'},
      ],
    },
    {
      'key': 'urine',
      'label': 'Urine',
      'status': 'normal',
      'summary': 'Urine test is clear',
      'findings': [
        {'kind': 'urine_protein', 'name': 'Urine protein', 'valueText': 'Negative', 'unit': '', 'refText': 'Negative', 'flag': 'normal'},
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
        {'at': '2026-12-01T00:00:00Z', 'value': 190, 'recordId': 'r2'},
      ],
      'direction': 'up',
      'flagLatest': 'high',
    },
  ],
  'latestReport': {'recordId': 'r2', 'title': 'Lipid profile', 'labName': 'City Lab', 'date': '2026-12-01'},
  'summary': {'text': 'Most results are in range. LDL cholesterol is above the lab’s range.', 'language': 'en'},
};

const _records = {
  'items': [
    {'id': 'r2', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Lipid profile', 'recordDate': '2026-12-01', 'hasResults': true, 'analysisStatus': 'done'},
    {'id': 'r1', 'type': 'lab_report', 'familyMemberId': 7, 'title': 'Lipid profile', 'recordDate': '2026-06-01', 'hasResults': true, 'analysisStatus': 'done'},
  ],
};

Map<String, _Handler> _routes({Object? Function()? insights, Map<String, _Handler> extra = const {}}) => {
      'GET /app/config': (_, __) => {
            'features': {'healthInsights': true, 'swara': true, 'doctorConsults': false},
            'support': {'phone': '+911800000000'},
          },
      'GET /family-members': (_, __) => [_asha],
      'GET /family-members/7': (_, __) => _asha,
      'GET /family-members/7/insights': (_, __) => (insights ?? () => _insights)(),
      'GET /records': (_, __) => _records,
      'GET /records/r2/files': (_, __) => {'url': ''},
      'GET /records/r9/files': (_, __) => {'url': ''},
      ...extra,
    };

Future<_Api> _open(WidgetTester tester, String screen, Map<String, _Handler> routes, {double text = 1}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  if (text != 1) tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final api = _Api(routes);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sampleDataProvider.overrideWith((ref) => false),
      apiClientProvider.overrideWithValue(api),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Consumer(builder: (c, ref, _) {
        ref.watch(liveConfigProvider); // as the app's shell does
        return nativeScreens[screen]!(c);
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
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    analysisPollDelay = const Duration(milliseconds: 20);
  });
  setUp(() {
    analysisMemberId = 7;
    viewedRecord = null;
  });

  group('analysis, live', () {
    testWidgets('done: summary with the not-a-doctor note, systems, lab ranges, flags, trends, alert help', (tester) async {
      final api = await _open(tester, 'Analysis', _routes());
      expect(find.textContaining('Most results are in range'), findsWidgets);
      expect(find.textContaining('Swara isn’t a doctor'), findsOneWidget);
      expect(find.text('Lipid profile'), findsOneWidget);
      // the heart (has a visual) and urine (a card of its own)
      expect(find.text('Heart and cholesterol'), findsWidgets);
      expect(find.text('Urine test'), findsWidgets);
      expect(find.text('Lab range: under 100 mg/dL'), findsOneWidget);
      expect(find.text('Lab range: Negative'), findsOneWidget);
      expect(find.text('190 mg/dL'), findsWidgets);
      expect(find.text('High'), findsOneWidget);
      expect(find.text('Negative'), findsOneWidget);
      // trends as small charts with their direction
      expect(find.text('Over time'), findsOneWidget);
      expect(find.text('Going up'), findsOneWidget);
      // alert-level results: a doctor (support here, consults are off) and Swara
      expect(find.text('Worth talking to a doctor about'), findsOneWidget);
      expect(find.text('Talk to a doctor'), findsWidgets);
      expect(find.text('Ask Swara'), findsOneWidget);
      // nothing from the design's sample
      expect(find.textContaining('Papa'), findsNothing);
      expect(find.textContaining('HbA1c'), findsNothing);
      expect(find.textContaining('Atorvastatin'), findsNothing);
      expect(find.text('ESTIMATED STRESS'), findsNothing);
      expect(find.text('Save to Records'), findsNothing);
      // the app's language goes to the server
      expect(api.calls, contains('GET /family-members/7/insights?lang=en'));
      await _close(tester);
    });

    testWidgets('nothing analysed yet: an empty state with Upload a lab report', (tester) async {
      await _open(tester, 'Analysis', _routes(insights: () => {'latest': null, 'insights': [], 'bodySystems': [], 'trends': [], 'latestReport': null}));
      expect(find.text('No lab reports read yet'), findsOneWidget);
      expect(find.text('Upload a lab report'), findsOneWidget);
      expect(find.textContaining('Papa'), findsNothing);
      await _close(tester);
    });

    testWidgets('health-data permission refused: asks for it, shows no results', (tester) async {
      await _open(
          tester, 'Analysis', _routes(insights: () => throw const ApiException('member_consent_required', status: 403)));
      expect(find.text('Their health details need their permission'), findsOneWidget);
      expect(find.text('I have their permission'), findsOneWidget);
      expect(find.text('Over time'), findsNothing);
      await _close(tester);
    });

    testWidgets('fits at 160% text', (tester) async {
      await _open(tester, 'Analysis', _routes(), text: 1.6);
      expect(tester.platformDispatcher.textScaleFactor, 1.6);
      expect(find.text('Over time'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('Hindi and Gujarati', (tester) async {
      for (final lang in ['hi', 'gu']) {
        await setLanguage(InMemoryStore(), lang);
        for (final s in ['Over time', 'See analysis', 'Try reading again', 'Reading your report…', 'Upload a lab report', 'Worth talking to a doctor about']) {
          expect(tr(s), isNot(s), reason: '$lang: $s');
        }
        final api = await _open(tester, 'Analysis', _routes());
        expect(find.text(tr('Over time')), findsOneWidget);
        expect(api.calls, contains('GET /family-members/7/insights?lang=$lang'));
        await _close(tester);
      }
      await setLanguage(InMemoryStore(), 'en');
    });
  });

  group('reading a report', () {
    setUp(() {
      analysingRecordIds = ['r9'];
      analysingTitle = 'Blood test';
      analysingWho = 'Asha';
      analysingForce = false;
      viewedRecord = HealthRecord(
          id: 'r9', memberId: 7, kind: RecordKind.report, title: 'Blood test', summary: '', date: DateTime(2026, 12, 20), source: 'upload');
    });

    testWidgets('pending, then done: opens the analysis', (tester) async {
      var n = 0;
      await _open(
          tester,
          'Analysing',
          _routes(extra: {
            'GET /records/r9': (_, __) => {'id': 'r9', 'analysisStatus': ++n < 2 ? 'pending' : 'done', 'hasResults': n >= 2},
          }));
      await _settle(tester, times: 8);
      expect(n, greaterThanOrEqualTo(2));
      expect(find.textContaining('Most results are in range'), findsWidgets);
      await _close(tester);
    });

    testWidgets('unclear: a kind message, the file stays viewable', (tester) async {
      await _open(tester, 'Analysing', _routes(extra: {'GET /records/r9': (_, __) => {'id': 'r9', 'analysisStatus': 'unclear'}}));
      await _settle(tester);
      expect(find.text('We couldn’t read this report clearly'), findsOneWidget);
      expect(find.text('See the file'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('not a lab report', (tester) async {
      await _open(tester, 'Analysing', _routes(extra: {'GET /records/r9': (_, __) => {'id': 'r9', 'analysisStatus': 'not_lab_report'}}));
      await _settle(tester);
      expect(find.text('This doesn’t look like a lab report'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('try again fails: says so kindly', (tester) async {
      analysingForce = true;
      final api = await _open(tester, 'Analysing', _routes(extra: {'POST /records/r9/analyse': (_, __) => {'status': 'failed', 'resultsCount': 0}}));
      await _settle(tester);
      expect(api.calls, contains('POST /records/r9/analyse'));
      expect(find.text('We couldn’t read this report right now'), findsOneWidget);
      expect(find.text('See the file'), findsOneWidget);
      expect(find.textContaining('HbA1c'), findsNothing);
      await _close(tester);
    });
  });

  group('reading again', () {
    setUp(() {
      analysingRecordIds = ['r9'];
      analysingTitle = 'Blood test';
      analysingWho = 'Asha';
      analysingForce = true;
      viewedRecord = HealthRecord(
          id: 'r9', memberId: 7, kind: RecordKind.report, title: 'Blood test', summary: '', date: DateTime(2026, 12, 20), source: 'upload');
    });

    testWidgets('a failed re-read keeps the earlier reading', (tester) async {
      await _open(
          tester,
          'Analysing',
          _routes(extra: {
            'POST /records/r9/analyse': (_, __) => {'status': 'unclear', 'resultsCount': 0},
            'GET /records/r9': (_, __) => {'id': 'r9', 'analysisStatus': 'done', 'hasResults': true},
          }));
      await _settle(tester);
      expect(find.text('Couldn’t read it again; showing the earlier reading'), findsOneWidget);
      expect(find.text('See analysis'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('no family member on the record: a kind message', (tester) async {
      await _open(
          tester,
          'Analysing',
          _routes(extra: {
            'POST /records/r9/analyse': (_, __) => throw const ApiException('member_required', status: 422),
          }));
      await _settle(tester);
      expect(find.text('Whose report is this?'), findsOneWidget);
      await _close(tester);
    });
  });

  group('record viewer', () {
    testWidgets('a lab report with results: See analysis', (tester) async {
      viewedRecord = HealthRecord(
          id: 'r2', memberId: 7, kind: RecordKind.report, title: 'Lipid profile', summary: '', date: DateTime(2026, 12, 1), source: 'upload', hasResults: true);
      await _open(tester, 'RecordViewer', _routes());
      expect(find.text('See analysis'), findsOneWidget);
      expect(find.text('Try reading again'), findsNothing);
      await _close(tester);
    });

    testWidgets('reading failed: Try reading again', (tester) async {
      viewedRecord = HealthRecord(
          id: 'r9', memberId: 7, kind: RecordKind.report, title: 'Blood test', summary: '', date: DateTime(2026, 12, 1), source: 'upload', analysisStatus: 'failed');
      await _open(tester, 'RecordViewer', _routes());
      expect(find.text('Try reading again'), findsOneWidget);
      expect(find.text('We couldn’t read this report. You can try again.'), findsOneWidget);
      expect(find.text('See analysis'), findsNothing);
      await _close(tester);
    });
  });

  testWidgets('compare: two reports of the member, arrows only where better is known', (tester) async {
    final api = await _open(
        tester,
        'CompareReports',
        _routes(extra: {
          'GET /records/compare': (q, _) => {
                'a': {'recordId': q!['a'], 'title': 'Lipid profile', 'labName': 'City Lab', 'date': '2026-06-01'},
                'b': {'recordId': q['b'], 'title': 'Lipid profile', 'labName': 'City Lab', 'date': '2026-12-01'},
                'rows': [
                  {'kind': 'ldl', 'name': 'LDL cholesterol', 'unit': 'mg/dL', 'aValue': 150, 'bValue': 190, 'change': 40, 'flagA': 'high', 'flagB': 'high', 'better': false},
                  {'kind': 'hdl', 'name': 'HDL cholesterol', 'unit': 'mg/dL', 'aValue': 44, 'bValue': 52, 'change': 8, 'flagA': 'normal', 'flagB': 'normal', 'better': true},
                  {'kind': 'tg', 'name': 'Triglycerides', 'unit': 'mg/dL', 'aValue': 140, 'bValue': 141, 'change': 1, 'flagA': 'normal', 'flagB': 'normal', 'better': null},
                ],
              },
        }));
    expect(api.calls, contains('GET /records/compare?a=r1&b=r2'));
    expect(find.text('LDL cholesterol'), findsOneWidget);
    expect(find.text('Change: +40 mg/dL'), findsOneWidget);
    expect(find.text('Triglycerides'), findsOneWidget);
    // better / worse arrows on two rows; none on the row with no call
    final arrows = find.byWidgetPredicate((w) => w is Icon && (w.semanticLabel == 'Better' || w.semanticLabel == 'Worse'));
    expect(arrows, findsNWidgets(2));
    expect(find.byIcon(CupertinoIcons.arrow_up_circle_fill), findsNWidgets(2));
    await _close(tester);
  });

  testWidgets('compare: permission refused and different people are said calmly', (tester) async {
    for (final (code, text) in const [
      ('member_consent_required', 'Their health details need their permission'),
      ('different_members', 'These reports are for different people'),
      ('same_record', 'Pick two different reports'),
    ]) {
      await _open(
          tester,
          'CompareReports',
          _routes(extra: {'GET /records/compare': (_, __) => throw ApiException(code, status: 422)}));
      expect(find.text(text), findsOneWidget, reason: code);
      await _close(tester);
    }
  });

  test('compare rows read text results (aText / bText)', () {
    final r = CompareRow.fromJson({'name': 'Urine sugar', 'unit': '', 'aValue': null, 'bValue': null, 'aText': 'Trace', 'bText': 'Nil', 'better': true});
    expect(r.aValue, 'Trace');
    expect(r.bValue, 'Nil');
  });

  group('home insights card', () {
    Future<void> card(WidgetTester tester, Map<String, Object?> insights) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sampleDataProvider.overrideWith((ref) => false),
          apiClientProvider.overrideWithValue(_Api(_routes(insights: () => insights))),
        ],
        child: const MaterialApp(home: Scaffold(body: Padding(padding: EdgeInsets.all(20), child: HomeInsightsCard()))),
      ));
      await _settle(tester, times: 4);
    }

    testWidgets('shows the family’s latest flags', (tester) async {
      await card(tester, _insights);
      expect(find.text('Worth a look in recent reports'), findsOneWidget);
      expect(find.text('Asha · LDL cholesterol is above the lab’s range'), findsOneWidget);
      await _close(tester);
    });

    testWidgets('hidden when there is nothing', (tester) async {
      await card(tester, {'insights': [], 'bodySystems': [], 'trends': []});
      expect(find.text('Worth a look in recent reports'), findsNothing);
      expect(find.byType(T), findsNothing);
      await _close(tester);
    });
  });
}
