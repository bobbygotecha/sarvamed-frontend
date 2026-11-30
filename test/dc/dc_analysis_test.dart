import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/dc/dc_analysis.dart';
import 'package:sarvamed/dc/dc_node.dart';

Future<DcNode> _screen() async {
  final raw = await rootBundle.loadString('assets/screens/Analysis.json');
  return DcNode.fromJson((jsonDecode(raw) as Map<String, dynamic>)['root']);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final api = FakeApi();

  setUp(() => dcAnalysisSystem.value = null);

  test("Papa's Analysis matches the design from the API", () async {
    final n = await _screen();
    await bindAnalysis(n, api, 2);
    final t = n.plainText;
    expect(t, contains('Papa · Thyrocare · 14 Nov 2026'));
    expect(t, contains('HbA1c and lipid profile'));
    expect(t, contains('3 need attention'));
    expect(t, contains('5 normal'));
    expect(t, contains('Heart and cholesterol'));
    expect(t, contains('Down from 141 in August'));
    expect(t, contains('132 mg/dL'));
    expect(t, contains('ESTIMATED STRESS'));
    expect(t, contains('Worth discussing at Papa’s next check-up'));
  });

  test('tapping another organ swaps the explanation and can swap back', () async {
    final n = await _screen();
    await bindAnalysis(n, api, 2);
    dcAnalysisSystem.value = 'kidney';
    await bindAnalysis(n, api, 2);
    var t = n.plainText;
    expect(t, contains('Kidney function looks normal'));
    expect(t, contains('88 mL/min'));
    expect(t, isNot(contains('ESTIMATED STRESS')));
    expect(t, isNot(contains('132 mg/dL Attention')));
    dcAnalysisSystem.value = 'heart';
    await bindAnalysis(n, api, 2);
    t = n.plainText;
    expect(t, contains('ESTIMATED STRESS'));
    expect(t, contains('Heart and cholesterol'));
  });

  test('an untested organ says so', () async {
    final n = await _screen();
    dcAnalysisSystem.value = 'liver';
    await bindAnalysis(n, api, 2);
    expect(n.plainText, contains('No liver results yet'));
  });

  test("Maa's Analysis uses her own results", () async {
    final n = await _screen();
    await bindAnalysis(n, api, 3);
    final t = n.plainText;
    expect(t, contains('Maa'));
    expect(t, contains('Vitamin D is low'));
    expect(t, isNot(contains('Papa')));
    expect(t, isNot(contains('HbA1c over time')));
    expect(t, contains('Maa’s doctor'));
    // the lower sections are rebuilt from her results, not Papa's sample
    expect(t, isNot(contains('Metformin')));
    expect(t, isNot(contains('HbA1c')));
    expect(t, contains('All results'));
    expect(t, contains('What to do next'));
    expect(t, contains('Share this with your doctor'));
    expect(t, contains('Questions to ask the doctor'));
    expect(t, contains('Vitamin D'));
  });

  test('switching members and back restores the designed sections', () async {
    final n = await _screen();
    await bindAnalysis(n, api, 3);
    await bindAnalysis(n, api, 2);
    final t = n.plainText;
    expect(t, contains('HbA1c over time'));
    expect(t, contains('Retest HbA1c in 3 months'));
  });
}
