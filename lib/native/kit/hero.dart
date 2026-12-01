import 'package:flutter/material.dart';

import 'kit.dart';

/// The dark navy page-top used by Doctor, Lab and profile screens: bleeds
/// under the status bar, rounded at the bottom, with faint rings.
class DarkHero extends StatelessWidget {
  const DarkHero(
      {super.key, required this.child, this.radius = 30, this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 22), this.rings = const [], this.clip = false});
  final bool clip;
  final Widget child;
  final double radius;
  final EdgeInsets padding;

  /// (right, top, size, alpha) for each decorative ring.
  final List<(double, double, double, int)> rings;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(left: 0, right: 0, top: -600, height: 601, child: Container(color: kNavyDeep)),
      Layered(
        clipBehavior: clip ? Clip.antiAlias : Clip.none,
        padding: padding.copyWith(top: padding.top + top),
        base: BoxDecoration(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
          gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyDeep, kNavy, kNavyMid], stops: [0, 0.55, 1]),
        ),
        overlay: BoxDecoration(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
          gradient: const RadialGradient(center: Alignment(0.7, -1), radius: 1.2, colors: [kGlow, Color(0x002A5590)], stops: [0, 0.6]),
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          for (final r in rings)
            Positioned(
              right: r.$1 - 20,
              top: r.$2 - top - padding.top,
              child: IgnorePointer(
                child: Container(
                    width: r.$3,
                    height: r.$3,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Color.fromARGB(r.$4, 180, 204, 203)))),
              ),
            ),
          child,
        ]),
      ),
    ]);
  }
}

/// A 44px translucent square button for dark headers.
class GlassSquare extends StatelessWidget {
  const GlassSquare(this.icon, {super.key, this.onTap, this.size = 20});
  final String icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Tap(
        scale: 0.92,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
              color: kWhite10, borderRadius: BorderRadius.circular(14), border: Border.all(color: kWhite16)),
          child: Center(child: Sv(icon, size: size, color: Colors.white)),
        ),
      );
}

/// The large white title of a dark page-top, with an optional line under it
/// and a control on the right.
class HeroTitle extends StatelessWidget {
  const HeroTitle(this.title, {super.key, this.sub, this.trailing, this.size = 28, this.subColor = kOnDark});
  final String title;
  final String? sub;
  final Widget? trailing;
  final double size;
  final Color subColor;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, size: size, w: 800, ls: size >= 24 ? -0.025 : -0.02, color: Colors.white, ellipsis: true),
            if (sub != null) ...[
              SizedBox(height: size >= 24 ? 2 : 0),
              T(sub!, size: size >= 24 ? 14 : 13, color: subColor, ellipsis: true),
            ],
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ]);
}
