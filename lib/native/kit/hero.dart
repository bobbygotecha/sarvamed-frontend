import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import 'glass_header.dart';
import 'kit.dart';

/// The dark navy page-top used by Doctor, Lab and profile screens: bleeds
/// under the status bar, rounded at the bottom, with faint rings.
class DarkHero extends StatelessWidget {
  const DarkHero(
      {super.key,
      required this.child,
      this.radius = 30,
      this.padding = const EdgeInsets.fromLTRB(20, 18, 20, 22),
      this.rings = const [],
      this.clip = false});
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
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyDeep, kNavyDeep, kNavyMid], stops: [0, 0.3, 1]),
        ),
        overlay: BoxDecoration(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
          // the glow sits low, so the top matches the solid status bar
          gradient: const RadialGradient(center: Alignment(0.8, 0.7), radius: 0.6, colors: [kGlow, kGlow00]),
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
  const GlassSquare(this.icon, {super.key, this.onTap, this.size = 20, this.label});
  final String icon;
  final VoidCallback? onTap;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    if (tap != null && glassHeaderHere(context)) {
      // iOS 26: the native glass bar draws it (these sit in dark page tops)
      final back = icon == 'k09c17d';
      return GlassHeaderItems.at(
        HeaderButton(
          id: back ? 'back' : 'g$icon',
          label: tr(label ?? iconLabel(icon) ?? ''),
          symbol: back ? 'chevron.backward' : null,
          icon: back ? null : icon,
          onTap: tap,
        ),
        dark: true,
      );
    }
    return _flutter();
  }

  Widget _flutter() => Tap(
        scale: 0.92,
        onTap: onTap,
        label: label ?? iconLabel(icon),
        child: LiquidGlass(
          width: 44,
          height: 44,
          dark: true,
          shape: BoxShape.circle,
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

/// A frosted strip of equal cells split by hairlines, for stats on navy.
class GlassStrip extends StatelessWidget {
  const GlassStrip(this.cells, {super.key, this.radius = 16});
  final List<Widget> cells;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: kWhite08, borderRadius: BorderRadius.circular(radius), border: Border.all(color: kWhite12)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: kWhite12),
              Expanded(child: cells[i]),
            ],
          ]),
        ),
      );
}

/// One cell of a [GlassStrip]: a big white value over a small label. With
/// [star] a gold rating star follows the value; with [onTap] it is a button.
class GlassStat extends StatelessWidget {
  const GlassStat(this.value, this.label, {super.key, this.size = 17, this.star = false, this.onTap});
  final String value;
  final String label;
  final double size;
  final bool star;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cell = Padding(
      padding: EdgeInsets.symmetric(vertical: size >= 20 ? 12 : 10, horizontal: 4),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(child: T(value, size: size, w: 800, color: Colors.white, ellipsis: true)),
          if (star) ...[const SizedBox(width: 3), Sv('k5f2444', size: size * 0.7, color: kStar)],
        ]),
        T(label, size: size >= 20 ? 12 : 11, color: kOnDark, ellipsis: true),
      ]),
    );
    return onTap == null ? cell : Tap(scale: 0.94, onTap: onTap, child: cell);
  }
}
