import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'tokens.dart';

/// Draws an SVG including its `<text>` runs (flutter_svg skips text), with
/// the text set in the app font on top of the picture.
Widget svgWithText(String svg, {double? width, double? height}) {
  final texts = <_SvgText>[];
  final stripped = svg.replaceAllMapped(RegExp(r'<text\b([^>]*)>([^<]*)</text>'), (m) {
    final t = _SvgText.parse(m.group(1)!, m.group(2)!);
    if (t != null) texts.add(t);
    return '';
  });
  final pic = SvgPicture.string(stripped, width: width, height: height, fit: BoxFit.contain);
  if (texts.isEmpty) return pic;
  final vb = RegExp(r'viewBox="([^"]*)"').firstMatch(svg)?.group(1)?.split(RegExp(r'[ ,]+')).map(double.tryParse).toList();
  final vbW = vb != null && vb.length == 4 ? vb[2] : width;
  final vbH = vb != null && vb.length == 4 ? vb[3] : height;
  if (vbW == null || vbH == null) return pic;
  return Stack(clipBehavior: Clip.none, children: [
    pic,
    Positioned.fill(child: CustomPaint(painter: _SvgTextPainter(texts, vbW, vbH))),
  ]);
}

Color _hex(String v) {
  var h = v.replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  return Color(int.tryParse('FF$h', radix: 16) ?? 0xFF000000);
}

class _SvgText {
  _SvgText(this.text, this.x, this.y, this.anchor, this.size, this.weight, this.color);
  final String text;
  final double x, y, size;
  final String anchor;
  final FontWeight weight;
  final Color color;

  static _SvgText? parse(String attrs, String text) {
    String? a(String n) => RegExp('(?:^|\\s)$n="([^"]*)"').firstMatch(attrs)?.group(1);
    final t = text.trim();
    if (t.isEmpty) return null;
    final w = int.tryParse(a('font-weight') ?? '') ?? 400;
    return _SvgText(
      t,
      double.tryParse(a('x') ?? '0') ?? 0,
      double.tryParse(a('y') ?? '0') ?? 0,
      a('text-anchor') ?? 'start',
      double.tryParse(a('font-size') ?? '') ?? 16,
      FontWeight.values[((w ~/ 100) - 1).clamp(0, 8)],
      _hex(a('fill') ?? '#000000'),
    );
  }
}

class _SvgTextPainter extends CustomPainter {
  _SvgTextPainter(this.texts, this.vbW, this.vbH);
  final List<_SvgText> texts;
  final double vbW, vbH;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width / vbW, size.height / vbH);
    final dx = (size.width - vbW * k) / 2;
    final dy = (size.height - vbH * k) / 2;
    for (final t in texts) {
      final tp = TextPainter(
        text: TextSpan(
            text: t.text, style: TextStyle(fontFamily: kFont, fontFamilyFallback: kFontFallback, fontSize: t.size * k, fontWeight: t.weight, color: t.color, height: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      final left = switch (t.anchor) { 'middle' => t.x * k - tp.width / 2, 'end' => t.x * k - tp.width, _ => t.x * k };
      tp.paint(canvas, Offset(dx + left, dy + t.y * k - base));
    }
  }

  @override
  bool shouldRepaint(_SvgTextPainter old) => old.texts != texts;
}
