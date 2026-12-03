import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// iOS 26 "Liquid Glass" for Flutter-drawn controls: whatever is behind is
/// blurred, a tint lies over it, light catches the top half, and a bright
/// rim runs round the edge, strongest top-left and bottom-right, as on a
/// rounded piece of glass.
///
/// [dark] is glass on a dark surface (the navy headers); [tint] colours it
/// (a sapphire button); neither is clear glass on the light pages.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 999,
    this.height,
    this.width,
    this.padding,
    this.dark = false,
    this.tint,
    this.blur = 18,
    this.shadow = true,
    this.shape = BoxShape.rectangle,
  });

  final Widget child;
  final double radius;
  final double? height;
  final double? width;
  final EdgeInsetsGeometry? padding;
  final bool dark;
  final Color? tint;
  final double blur;
  final bool shadow;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final circle = shape == BoxShape.circle;
    final r = BorderRadius.circular(circle ? 999 : radius);
    final fill = tint ?? (dark ? const Color(0x24FFFFFF) : const Color(0xB8FFFFFF));
    final coloured = tint != null;
    final body = ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: CustomPaint(
          foregroundPainter: _Rim(r, dark: dark || coloured),
          child: Container(
            height: height,
            width: width,
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: r,
              // the tint, with light falling on the top half falling on the top half
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.5, 1],
                colors: [
                  Color.alphaBlend(Color(coloured ? 0x40FFFFFF : (dark ? 0x26FFFFFF : 0x66FFFFFF)), fill),
                  fill,
                  Color.alphaBlend(Color(coloured ? 0x14000000 : 0x05000000), fill),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
    if (!shadow) return body;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: coloured ? tint!.withValues(alpha: 0.32) : Color(dark ? 0x26000000 : 0x1410243E),
            blurRadius: coloured ? 22 : 18,
            offset: Offset(0, coloured ? 10 : 6),
          ),
        ],
      ),
      child: body,
    );
  }
}

/// The glass edge: a hairline that brightens where light would catch it.
class _Rim extends CustomPainter {
  _Rim(this.radius, {required this.dark});
  final BorderRadius radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = radius.toRRect(rect).deflate(0.5);
    final hi = dark ? 0.55 : 0.95;
    final lo = dark ? 0.08 : 0.25;
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.35, 0.65, 1],
          colors: [
            Colors.white.withValues(alpha: hi),
            Colors.white.withValues(alpha: lo),
            Colors.white.withValues(alpha: lo),
            Colors.white.withValues(alpha: hi * 0.6),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Rim old) => old.radius != radius || old.dark != dark;
}

/// Tints for coloured glass: the app's sapphire buttons and navy pills.
const kGlassSapphire = Color(0xF0234A80);
const kGlassNavy = Color(0xEB1A3560);
