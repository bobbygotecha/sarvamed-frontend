import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/native/kit/tokens.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('body text colours pass WCAG AA on white', () {
    for (final c in [kInk, kInk2, kBody, kSub, kSapphire, kAzure]) {
      expect(contrast(c, Colors.white), greaterThanOrEqualTo(4.5));
    }
  });

  test('status text passes AA on its tint', () {
    for (final t in [Tone.blue, Tone.green, Tone.amber, Tone.red]) {
      expect(contrast(t.fg, t.bg), greaterThanOrEqualTo(4.5), reason: t.name);
    }
  });

  test('secondary text on navy passes AA', () {
    expect(contrast(kOnDark, kNavy), greaterThanOrEqualTo(4.5));
    expect(contrast(Colors.white, kSapphire), greaterThanOrEqualTo(4.5));
  });
}
