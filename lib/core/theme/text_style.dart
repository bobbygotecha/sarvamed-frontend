import 'package:flutter/painting.dart';

import 'typography.dart';

/// A text style from the design's CSS values: size in px, letter spacing in
/// em and line height as a multiplier.
TextStyle smStyle(
  double size,
  FontWeight weight,
  Color color, {
  double ls = 0,
  double? height,
}) =>
    TextStyle(
      fontFamily: SmText.family,
      fontFamilyFallback: SmText.fallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: ls * size,
      height: height,
    );
