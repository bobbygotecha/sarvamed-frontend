import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../data/history.dart';
import 'kit.dart';

/// Every past reading of one test: a chart with the healthy range shaded,
/// then the readings with how each changed.
Future<void> showTrendSheet(BuildContext context, ResultHistory h, {String? who}) => showAppSheet<void>(
      context,
      title: h.name,
      subtitle: [if (who != null) who, h.range, '${h.points.length} ${h.points.length == 1 ? 'reading' : 'readings'}']
          .where((x) => x.isNotEmpty)
          .join(' · '),
      builder: (c, sc) => SheetList(controller: sc, padding: sheetPad(c), children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              T(fmtNum(h.latest), size: 34, w: 500, ls: -0.03),
              const SizedBox(width: 5),
              T(h.unit, size: 14, color: kSub),
              const Spacer(),
              _ChangeChip(h),
            ]),
            const SizedBox(height: 14),
            SizedBox(height: 190, child: TrendChart(h)),
          ]),
        ),
        const SizedBox(height: 18),
        const Padding(padding: EdgeInsets.only(left: 4, bottom: 8), child: Label('READINGS', size: 11, ls: 0.12)),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
          child: Column(children: [
            for (var i = h.points.length - 1; i >= 0; i--) ...[
              if (i < h.points.length - 1) const Divider(height: 1, thickness: 1, indent: 16, color: kLine),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(children: [
                  Expanded(child: T(DateFormat('d MMM yyyy').format(h.points[i].$1), size: 14.5, w: 600)),
                  if (i > 0) _delta(h, h.points[i - 1].$2, h.points[i].$2),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 84,
                    child: T('${fmtNum(h.points[i].$2)} ${h.unit}', size: 14.5, w: 800, align: TextAlign.right,
                        color: h.inRange(h.points[i].$2) ? kInk : kAmber),
                  ),
                ]),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        const T('Ranges are the lab’s. Small changes between tests are normal; ask your doctor what matters for you.',
            size: 12.5, lh: 1.45, color: kSub),
      ]),
    );

Widget _delta(ResultHistory h, double before, double now) {
  final c = h.change(before, now);
  final diff = now - before;
  final color = c > 0 ? kGreen : (c < 0 ? kAmber : kSub);
  return Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(diff == 0 ? CupertinoIcons.minus : (diff > 0 ? CupertinoIcons.arrow_up_right : CupertinoIcons.arrow_down_right),
        size: 13, color: color),
    const SizedBox(width: 3),
    T(diff == 0 ? 'same' : fmtNum(diff.abs()), size: 12.5, w: 700, color: color),
  ]);
}

class _ChangeChip extends StatelessWidget {
  const _ChangeChip(this.h);
  final ResultHistory h;

  @override
  Widget build(BuildContext context) {
    if (h.points.length < 2) return const SizedBox.shrink();
    final c = h.change(h.points[h.points.length - 2].$2, h.latest);
    final (label, fg, bg) = switch (c) {
      1 => ('Improving', kGreen, kGreenTint),
      -1 => ('Getting worse', kAmber, kAmberTint),
      _ => ('Steady', kSub, kBg),
    };
    return Pill(label, bg: bg, fg: fg, size: 12, w: 800, h: 26, padX: 10);
  }
}

/// A small line chart of the readings over the healthy band.
class TrendChart extends StatelessWidget {
  const TrendChart(this.h, {super.key, this.labels = true});
  final ResultHistory h;
  final bool labels;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _TrendPainter(h, labels), size: Size.infinite);
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.h, this.labels);
  final ResultHistory h;
  final bool labels;

  @override
  void paint(Canvas canvas, Size size) {
    final vals = [for (final p in h.points) p.$2, if (h.low != null) h.low!, if (h.high != null) h.high!];
    var lo = vals.reduce(math.min), hi = vals.reduce(math.max);
    final pad = (hi - lo) * 0.18 + (hi == lo ? 1 : 0);
    lo -= pad;
    hi += pad;
    final top = labels ? 18.0 : 4.0, bottom = labels ? 22.0 : 4.0;
    final ch = size.height - top - bottom;
    double y(double v) => top + ch * (1 - (v - lo) / (hi - lo));
    final n = h.points.length;
    double x(int i) => n == 1 ? size.width / 2 : 14 + (size.width - 28) * i / (n - 1);

    // healthy band
    final bandTop = y(h.high ?? hi), bandBottom = y(h.low ?? lo);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(0, bandTop, size.width, bandBottom), const Radius.circular(8)),
      Paint()..color = const Color(0x1A1E6B45),
    );
    final dash = Paint()
      ..color = const Color(0x661E6B45)
      ..strokeWidth = 1;
    for (final v in [h.low, h.high].whereType<double>()) {
      for (var dx = 0.0; dx < size.width; dx += 7) {
        canvas.drawLine(Offset(dx, y(v)), Offset(math.min(dx + 3.5, size.width), y(v)), dash);
      }
    }

    // line
    if (n > 1) {
      final path = Path()..moveTo(x(0), y(h.points[0].$2));
      for (var i = 1; i < n; i++) {
        final px = x(i - 1), py = y(h.points[i - 1].$2), cx = x(i), cy = y(h.points[i].$2);
        path.cubicTo((px + cx) / 2, py, (px + cx) / 2, cy, cx, cy);
      }
      final fill = Path.from(path)
        ..lineTo(x(n - 1), top + ch)
        ..lineTo(x(0), top + ch)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x26193A65), Color(0x00193A65)])
              .createShader(Rect.fromLTWH(0, top, size.width, ch)),
      );
      canvas.drawPath(
          path,
          Paint()
            ..color = kSapphire
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round);
    }

    // points and labels
    final fmt = DateFormat(h.points.first.$1.year == h.points.last.$1.year ? 'MMM' : 'MMM yy');
    for (var i = 0; i < n; i++) {
      final v = h.points[i].$2, c = Offset(x(i), y(v));
      final ok = h.inRange(v);
      canvas.drawCircle(c, 6, Paint()..color = Colors.white);
      canvas.drawCircle(c, 4.2, Paint()..color = ok ? kSapphire : kOrange);
      if (!labels) continue;
      _text(canvas, fmtNum(v), Offset(c.dx, c.dy - 17), size: 11.5, w: FontWeight.w800, color: ok ? kInk : kAmber);
      _text(canvas, fmt.format(h.points[i].$1), Offset(c.dx, size.height - 15), size: 11, color: kSub);
    }
  }

  void _text(Canvas canvas, String s, Offset center, {double size = 11, FontWeight w = FontWeight.w500, Color color = kSub}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: kFont, fontFamilyFallback: kFontFallback, fontSize: size, fontWeight: w, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.h != h;
}
