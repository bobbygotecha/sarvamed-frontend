import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/dc/dc_anim.dart';

void main() {
  test('parses the bob animation and moves with time', () {
    final a = DcAnimSpec.parse({'animation': 'srBob 3.4s ease-in-out infinite'});
    expect(a, isNotNull);
    expect(a!.dur, 3.4);
    expect(a.iterations, double.infinity);
    final start = a.at(0)!;
    expect(start.$1.ty, closeTo(0, 1e-6));
    final quarter = a.at(3.4 * 0.25)!;
    expect(quarter.$1.ty, closeTo(-6, 0.01));
    // loops
    expect(a.at(3.4)!.$1.ty, closeTo(0, 0.01));
  });

  test('one-shot with both fill holds the end state and fades in', () {
    final a = DcAnimSpec.parse({'animation': 'smUp .35s ease both'})!;
    expect(a.at(0)!.$2, closeTo(0, 1e-6));
    expect(a.at(10)!.$2, closeTo(1, 1e-6));
    expect(a.finishedAt(10), isTrue);
  });

  test('delay is honoured and unknown names are ignored', () {
    final a = DcAnimSpec.parse({'animation': 'smUp .35s ease both', 'animation-delay': '1s'})!;
    expect(a.at(0.5)!.$2, closeTo(0, 1e-6)); // backwards fill holds the first frame
    expect(DcAnimSpec.parse({'animation': 'nope 1s linear infinite'}), isNull);
    expect(dcOriginOf('50% 90%').y, closeTo(0.8, 0.001));
  });
}
