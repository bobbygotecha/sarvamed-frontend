import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/core/theme/tokens.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('body text colours pass WCAG AA on white', () {
    for (final c in [
      SmColors.textPrimary,
      SmColors.textStrong,
      SmColors.textBody,
      SmColors.textSecondary,
      SmColors.careTealText,
    ]) {
      expect(contrast(c, SmColors.surface), greaterThanOrEqualTo(4.5));
    }
  });

  test('status text passes AA on its tint', () {
    expect(contrast(SmColors.successText, SmColors.successTint), greaterThanOrEqualTo(4.5));
    expect(contrast(SmColors.warningText, SmColors.warningTint), greaterThanOrEqualTo(4.5));
    expect(contrast(SmColors.dangerText, SmColors.dangerTint), greaterThanOrEqualTo(4.5));
  });

  test('white text on the sapphire button passes AA', () {
    expect(contrast(Colors.white, SmColors.sapphire), greaterThanOrEqualTo(4.5));
  });
}
