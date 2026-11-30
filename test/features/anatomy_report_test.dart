import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/api/fake_api.dart';
import 'package:sarvamed/features/anatomy/anatomy_report.dart';

void main() {
  test("Papa's insights become the design's dots", () async {
    final ins = await FakeApi().getMap('/family-members/2/insights');
    final r = reportFromInsights(ins);
    final byKey = {for (final e in r) e.key: e};
    expect(byKey['heart']!.value, 'LDL 132 mg/dL');
    expect(byKey['heart']!.tone, 'warn');
    expect(byKey['pancreas']!.value, 'HbA1c 7.4 %');
    expect(byKey['kidney_r']!.tone, 'ok');
    // untested organs still show as quiet dots
    expect(byKey['liver']!.tone, 'none');
    expect(byKey['lung_l']!.tone, 'none');
  });

  test('systemic results (vitamins) become pills, bones and thyroid map to structures', () async {
    final r = reportFromInsights(await FakeApi().getMap('/family-members/3/insights'));
    final byKey = {for (final e in r) e.key: e};
    expect(byKey['systemic:vitamins']!.systemic, isTrue);
    expect(byKey['systemic:vitamins']!.tone, 'warn');
    expect(byKey['femur_l']!.label, 'Bones');
    expect(byKey['larynx']!.anchor, isNotNull);
  });

  test('a tapped structure finds its report entry', () async {
    final r = reportFromInsights(await FakeApi().getMap('/family-members/2/insights'));
    expect(reportFor(r, 'kidney_l')!.label, 'Kidneys');
    expect(reportFor(r, 'coronary_arteries')!.key, 'heart');
    expect(reportFor(r, 'skull'), isNull);
  });
}
