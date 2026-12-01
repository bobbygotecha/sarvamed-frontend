import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The bridge pill: a capsule split in two halves on a 38° axis with a
/// 7-unit gap. [split] is 0 when the halves are joined at their resting
/// gap, and larger values slide them apart along the axis (used by the
/// splash animation).
class SmPill extends StatelessWidget {
  const SmPill({
    super.key,
    this.size = 48,
    this.left = SmColors.sapphire,
    this.right = SmColors.careTeal,
    this.split = 0,
  });

  final double size;
  final Color left;
  final Color right;

  /// Extra distance, in logo units (100 = full size), each half is pushed
  /// away from the centre along the pill's axis.
  final double split;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PillPainter(left, right, split)),
    );
  }
}

class _PillPainter extends CustomPainter {
  _PillPainter(this.left, this.right, this.split);

  final Color left;
  final Color right;
  final double split;

  // Geometry in a 100 x 100 box, from the final logo (C3).
  static const double _angle = -38 * math.pi / 180;

  Path _half(bool isLeft) {
    final p = Path();
    if (isLeft) {
      p.moveTo(48.5, 31);
      p.lineTo(29, 31);
      p.arcToPoint(const Offset(29, 69), radius: const Radius.circular(19), clockwise: false);
      p.lineTo(48.5, 69);
    } else {
      p.moveTo(55.5, 31);
      p.lineTo(75, 31);
      p.arcToPoint(const Offset(75, 69), radius: const Radius.circular(19));
      p.lineTo(55.5, 69);
    }
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.save();
    canvas.scale(s);
    // Rotate about the pill's centre.
    canvas.translate(52, 50);
    canvas.rotate(_angle);
    canvas.translate(-52, -50);

    canvas.save();
    canvas.translate(-split, 0);
    canvas.drawPath(
        _half(true),
        Paint()
          ..color = left
          ..isAntiAlias = true);
    canvas.restore();

    canvas.save();
    canvas.translate(split, 0);
    canvas.drawPath(
        _half(false),
        Paint()
          ..color = right
          ..isAntiAlias = true);
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(_PillPainter old) => old.left != left || old.right != right || old.split != split;
}

/// The SarvaMed lockup: सर्व, the pill, Med. Night is the primary version
/// (on dark); the inverted one is for light surfaces.
class SmLogo extends StatelessWidget {
  const SmLogo({super.key, this.height = 44, this.onDark = true});

  /// Height of the pill; the lettering scales with it.
  final double height;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final ink = onDark ? Colors.white : SmColors.sapphire;
    final pillLeft = onDark ? SmColors.platinum : SmColors.sapphire;
    final fontSize = height * 0.78;
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      color: ink,
      height: 1,
      letterSpacing: -fontSize * 0.02,
    );
    return Semantics(
      label: 'SarvaMed',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('सर्व', style: style.copyWith(fontFamily: 'NotoSansDevanagari')),
          SmPill(size: height * 1.2, left: pillLeft),
          Text('Med', style: style.copyWith(fontFamily: 'PlusJakartaSans')),
        ],
      ),
    );
  }
}
