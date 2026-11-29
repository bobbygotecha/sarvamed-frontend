import 'package:flutter/material.dart';

import 'tokens.dart';

/// Type scale: one family, Plus Jakarta Sans, 12px to 34px. Heavy weights
/// for hierarchy, regular for reading. Letter spacing is the design's em
/// value multiplied by the size, because Flutter takes logical pixels.
abstract final class SmText {
  static const String family = 'PlusJakartaSans';
  static const List<String> fallback = ['NotoSansDevanagari'];

  static TextStyle _s(
    double size,
    FontWeight weight,
    double em, {
    double height = 1.2,
    Color color = SmColors.textPrimary,
  }) =>
      TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: size * em,
        height: height,
        color: color,
      );

  static final display = _s(34, FontWeight.w800, -0.03, height: 1.1);
  static final h1 = _s(28, FontWeight.w800, -0.025, height: 1.15);
  static final h2 = _s(24, FontWeight.w800, -0.02, height: 1.2);
  static final title = _s(19, FontWeight.w800, -0.015, height: 1.25);
  static final section = _s(17, FontWeight.w800, -0.01, height: 1.3);
  static final bodyStrong =
      _s(15, FontWeight.w700, 0, height: 1.5, color: SmColors.textStrong);
  static final body =
      _s(15, FontWeight.w400, 0, height: 1.5, color: SmColors.textBody);
  static final small =
      _s(13, FontWeight.w500, 0, height: 1.45, color: SmColors.textSecondary);
  static final overline =
      _s(12, FontWeight.w800, 0.12, height: 1.3, color: SmColors.textSecondary);

  /// Button label, 16px bold.
  static final button = _s(16, FontWeight.w700, 0, height: 1.2, color: Colors.white);
}
