import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/native/data/interactions.dart';

void main() {
  test('knows brand names', () {
    expect(medicineKey('Thyronorm 50 mcg'), 'levothyroxine');
    expect(medicineKey('Shelcal 500'), 'calcium');
    expect(medicineKey('Pan 40'), 'pantoprazole');
    expect(medicineKey('Paracetamol 650'), isNull);
  });

  test('thyroid tablet and calcium too close together', () {
    final found = checkInteractions([
      (name: 'Thyronorm 50 mcg', at: DateTime(2026, 12, 2, 7)),
      (name: 'Shelcal 500', at: DateTime(2026, 12, 2, 9)),
    ]);
    expect(found, hasLength(1));
    expect(found.single.pair, 'Thyronorm + Shelcal');
    expect(found.single.severity, Severity.space);
    expect(found.single.gapNow, 2);
  });

  test('far enough apart is fine', () {
    expect(
        checkInteractions([
          (name: 'Thyronorm 50 mcg', at: DateTime(2026, 12, 2, 7)),
          (name: 'Shelcal 500', at: DateTime(2026, 12, 2, 13)),
        ]),
        isEmpty);
  });

  test('blood pressure tablet with a painkiller needs a doctor', () {
    final found = checkInteractions([(name: 'Telmisartan 40 mg', at: null), (name: 'Combiflam', at: null)]);
    expect(found.single.severity, Severity.ask);
  });

  test('Papa’s usual medicines don’t clash', () {
    expect(
        checkInteractions([
          (name: 'Telmisartan 40 mg', at: null),
          (name: 'Metformin 500 mg', at: null),
          (name: 'Atorvastatin 10 mg', at: null),
        ]),
        isEmpty);
  });
}
