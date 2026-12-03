import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/native/data/history.dart';

ResultHistory _h({double? low, double? high}) => ResultHistory(name: 'x', unit: '', low: low, high: high, points: [(DateTime(2026), 1)]);

void main() {
  test('lower is better when there is only an upper limit', () {
    expect(_h(high: 100).change(141, 132), 1);
    expect(_h(high: 5.7).change(7.1, 7.4), -1);
  });

  test('moving inside the healthy range is steady', () {
    expect(_h(low: 60).change(90, 88), 0);
    expect(_h(low: 0.7, high: 1.3).change(0.8, 1.2), 0);
  });

  test('coming back into range is better', () {
    expect(_h(low: 30).change(18, 32), 1);
  });
}
