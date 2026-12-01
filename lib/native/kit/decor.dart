import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'kit.dart' show Sv;
import 'tokens.dart';

/// A dashed outline around [child]: rounded rectangle, or a circle when
/// [circle] is set. [fill] paints underneath the dashes.
class Dashed extends StatelessWidget {
  const Dashed(
      {super.key,
      required this.child,
      this.radius = 18,
      this.color = const Color(0xFFA9B7CB),
      this.stroke = 1.5,
      this.dash = 5,
      this.gap = 4,
      this.fill,
      this.circle = false});
  final Widget child;
  final double radius;
  final Color color;
  final double stroke;
  final double dash;
  final double gap;
  final Color? fill;
  final bool circle;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DashPainter(this), child: child);
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.d);
  final Dashed d;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = (Offset.zero & s).deflate(d.stroke / 2);
    final path = d.circle ? (Path()..addOval(rect)) : (Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(d.radius))));
    if (d.fill != null) canvas.drawPath(path, Paint()..color = d.fill!);
    final p = Paint()
      ..color = d.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = d.stroke;
    for (final m in path.computeMetrics()) {
      for (double x = 0; x < m.length; x += d.dash + d.gap) {
        canvas.drawPath(m.extractPath(x, math.min(x + d.dash, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

/// A horizontal dashed rule that fills its width.
class DashedLine extends StatelessWidget {
  const DashedLine({super.key, this.color = kDash, this.dash = 3, this.gap = 3, this.stroke = 1});
  final Color color;
  final double dash;
  final double gap;
  final double stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(double.infinity, stroke), painter: _LinePainter(color, dash, gap, stroke));
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.c, this.dash, this.gap, this.stroke);
  final Color c;
  final double dash, gap, stroke;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = c
      ..strokeWidth = stroke;
    for (double x = 0; x < s.width; x += dash + gap) {
      canvas.drawLine(Offset(x, stroke / 2), Offset(math.min(x + dash, s.width), stroke / 2), p);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => false;
}

/// A circular progress ring with an optional centre [child]; animates to [value].
class ProgressRing extends StatelessWidget {
  const ProgressRing(
      {super.key,
      required this.value,
      this.size = 72,
      this.stroke = 6,
      this.color = kTeal,
      this.track = const Color(0x26FFFFFF),
      this.child,
      this.animate = true});
  final double value;
  final double size;
  final double stroke;
  final Color color;
  final Color track;
  final Widget? child;
  final bool animate;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: animate ? 0 : value, end: value),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(painter: _RingPainter(v, stroke, color, track), child: Center(child: child)),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.stroke, this.color, this.track);
  final double v, stroke;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size s) {
    final r = (Offset.zero & s).deflate(stroke / 2 + 1);
    canvas.drawArc(
        r,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = track);
    if (v > 0) {
      canvas.drawArc(
          r,
          -math.pi / 2,
          math.pi * 2 * v,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round
            ..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color;
}

/// A tinted rounded square holding one icon: the design's list/row leading.
class IconTile extends StatelessWidget {
  const IconTile(this.icon,
      {super.key, this.size = 40, this.iconSize, this.tone = Tone.blue, this.bg, this.fg, this.radius = 12, this.shadow});
  final String icon;
  final double size;
  final double? iconSize;
  final Tone tone;
  final Color? bg;
  final Color? fg;
  final double radius;
  final List<BoxShadow>? shadow;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg ?? tone.bg, borderRadius: BorderRadius.circular(radius), boxShadow: shadow),
        child: Center(child: Sv(icon, size: iconSize ?? (size * 0.475).roundToDouble(), color: fg ?? tone.fg)),
      );
}
