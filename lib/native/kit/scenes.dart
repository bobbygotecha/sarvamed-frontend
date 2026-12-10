import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/device/sounds.dart';
import 'kit.dart';
import 'native_glass.dart';

/// The soft white-to-mist backdrop with two coloured glows used by the
/// mascot moments (verify, placed, delivered, errors).
class SoftBackdrop extends StatelessWidget {
  const SoftBackdrop({super.key, this.centerY = 0.28, this.lowGlowTop = 420});
  final double centerY; // 0..1 of the height, like CSS "at 50% 28%"
  final double lowGlowTop;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, centerY * 2 - 1),
              radius: 1.0,
              colors: const [Colors.white, kCloud, kBorder],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
      ),
      glow(top: top + lowGlowTop, left: -120, size: 360, color: kHaloSoft70),
      glow(top: top + 120, right: -140, size: 360, color: kTeal45),
    ]);
  }
}

Widget glow({required double top, double? left, double? right, required double size, required Color color}) => Positioned(
      top: top,
      left: left,
      right: right,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              shape: BoxShape.circle, gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)], stops: const [0, 0.68])),
        ),
      ),
    );

/// Swara drawn from a few frames that cycle (blink/talk), bobbing, on a halo.
class MascotFrames extends StatefulWidget {
  const MascotFrames(this.frames, {super.key, this.size = 210, this.halo = kHalo45, this.ms = 1500, this.pop = false});
  final List<String> frames;
  final double size;
  final Color halo;
  final int ms;
  final bool pop;

  static const worried = [
    'e4699fe122dee3cc7e78b8de2956dbfd.png',
    '980aeecf41d2c453d8d519a9932a223c.png',
    'c6748ea9a2e7ddf2e3aab0c72a989d02.png'
  ];
  static const happy = ['ab7bd33d805e0567099ee01071bae868.png'];

  @override
  State<MascotFrames> createState() => _MascotFramesState();
}

class _MascotFramesState extends State<MascotFrames> with TickerProviderStateMixin {
  late final AnimationController _f = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms * widget.frames.length));
  late final AnimationController _pop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700), value: widget.pop ? 0 : 1);

  @override
  void initState() {
    super.initState();
    if (motionOff) {
      _pop.value = 1;
      return;
    }
    if (widget.frames.length > 1) _f.repeat();
    if (widget.pop) _pop.forward();
  }

  @override
  void dispose() {
    _f.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s + 10,
      height: s + 10,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          width: s + 10,
          height: s + 10,
          decoration:
              BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [widget.halo, widget.halo.withValues(alpha: 0)])),
        ),
        ScaleTransition(
          scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
          child: Bob(
            child: AnimatedBuilder(
              animation: _f,
              builder: (_, __) => img(widget.frames[(_f.value * widget.frames.length).floor() % widget.frames.length], w: s, h: s),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Falling confetti over a [width] x [height] box.
class Confetti extends StatefulWidget {
  const Confetti({super.key, required this.width, required this.height});
  final double width;
  final double height;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  static const _bits = [
    (0.10, kTeal, 0.0, 8.0, 14.0),
    (0.22, kAzure, 0.4, 6.0, 10.0),
    (0.36, kGold, 0.8, 8.0, 8.0),
    (0.52, kSapphire, 0.2, 6.0, 14.0),
    (0.66, kTeal, 1.1, 8.0, 10.0),
    (0.78, kMint, 0.6, 6.0, 12.0),
    (0.90, kAzure, 1.4, 8.0, 8.0),
  ];

  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (motionOff) return SizedBox(width: widget.width, height: widget.height);
    return IgnorePointer(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Stack(clipBehavior: Clip.none, children: [
            for (final b in _bits)
              Builder(builder: (_) {
                final v = ((_c.value * 2.6 - b.$3) / 2.6) % 1;
                return Positioned(
                  left: widget.width * b.$1,
                  top: -10 + widget.height * v,
                  child: Opacity(
                    opacity: (1 - v).clamp(0, 1),
                    child: Transform.rotate(
                      angle: v * 4 * math.pi,
                      child: Container(
                          width: b.$4, height: b.$5, decoration: BoxDecoration(color: b.$2, borderRadius: BorderRadius.circular(2))),
                    ),
                  ),
                );
              }),
          ]),
        ),
      ),
    );
  }
}

/// The frosted bottom sheet that sits over a backdrop (not a modal).
class GlassSheet extends StatelessWidget {
  const GlassSheet({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(22, 28, 22, 24), this.opaque = false});
  final Widget child;
  final EdgeInsets padding;
  final bool opaque;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final p = padding.copyWith(bottom: bottom > 0 ? bottom + 4 : padding.bottom);
    final deco = BoxDecoration(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      color: opaque ? Colors.white : null,
      gradient: opaque ? null : const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [kWhite95, kWhite82]),
      border: opaque
          ? null
          : const Border(
              top: BorderSide(color: Colors.white), left: BorderSide(color: Colors.white), right: BorderSide(color: Colors.white)),
      boxShadow: [sh(0, -18, 40, kInk10)],
    );
    final body = Container(padding: p, decoration: deco, child: child);
    return FadeIn(
      dy: 60,
      ms: 550,
      child: opaque
          ? body
          : ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24), child: body),
            ),
    );
  }
}

/// A plain screen shell for full-bleed moments: status bar style + body.
Widget scene({required List<Widget> children, bool dark = false, Color bg = kBg, bool canPop = true}) =>
    AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: PopScope(canPop: canPop, child: Scaffold(backgroundColor: bg, body: Stack(children: children))),
    );

/// A 44px white rounded square with an icon, for headers over backdrops.
class IconBtn extends StatelessWidget {
  const IconBtn(this.icon, {super.key, this.onTap, this.dark = false, this.round = false, this.label});
  final String icon;
  final VoidCallback? onTap;
  final bool dark;
  final bool round;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final drawn = Semantics(
      button: true,
      label: trn(label),
      child: Tap(
        scale: 0.92,
        onTap: onTap,
        child: LiquidGlass(
          width: 44,
          height: 44,
          dark: dark,
          shape: BoxShape.circle,
          child: Center(child: Sv(icon, size: 20, color: dark ? Colors.white : kInk)),
        ),
      ),
    );
    // On iOS 26+, Apple's round glass button.
    return NativeGlassButton(
      label: label ?? '',
      iconKey: icon,
      iconColor: dark ? Colors.white : kInk,
      iconSize: 20,
      circle: true,
      dark: dark,
      onTap: onTap,
      fallback: drawn,
    );
  }
}

/// Swara celebrating: pops in with confetti falling around her.
class Celebration extends StatefulWidget {
  const Celebration({super.key, this.size = 210, this.width, this.height});
  final double size;
  final double? width;
  final double? height;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration> {
  @override
  void initState() {
    super.initState();
    // the chime lands with Swara's pop
    Future<void>.delayed(const Duration(milliseconds: 180), Sounds.success);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size, width = widget.width, height = widget.height;
    final w = width ?? size + 40;
    final h = height ?? size + 20;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(alignment: Alignment.center, children: [
        Confetti(width: w, height: h + 20),
        MascotFrames(MascotFrames.happy, size: size, halo: kHalo45, pop: true),
      ]),
    );
  }
}

/// A finished moment (booked, delivered): close button, celebrating Swara,
/// a title and line, and a frosted sheet with the details and actions.
/// The upper part shrinks to fit on small phones instead of overlapping.
class SuccessScene extends StatelessWidget {
  const SuccessScene(
      {super.key, required this.title, required this.subtitle, required this.sheet, required this.onClose, this.mascot = 210});
  final String title;
  final Widget subtitle;
  final Widget sheet;
  final VoidCallback onClose;
  final double mascot;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return scene(children: [
      const SoftBackdrop(),
      Column(children: [
        SizedBox(height: top + 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kPad),
          child: Row(children: [const Spacer(), IconBtn('k4b8ed7', label: 'Close', onTap: onClose)]),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Celebration(size: mascot, width: mascot + 42, height: mascot + 10),
              const SizedBox(height: 2),
              T(title, size: 26, w: 800, ls: -0.02),
              const SizedBox(height: 4),
              subtitle,
              const SizedBox(height: 16),
            ]),
          ),
        ),
        GlassSheet(padding: const EdgeInsets.fromLTRB(22, 24, 22, 22), child: sheet),
      ]),
    ]);
  }
}

/// A small empty state: Swara, a title and a line, for lists with nothing in
/// them yet or nothing that matches.
class SwaraEmpty extends StatelessWidget {
  const SwaraEmpty(this.title, {super.key, this.body, this.frames = searching, this.size = 120, this.top = 24});
  final String title;
  final String? body;
  final List<String> frames;
  final double size;
  final double top;

  static const searching = ['d85e4e1c6529a3622d2042204de59656.png', '3569b2ad85c2b6a29ab8c99e860d5442.png'];
  static const relaxed = ['1a667929f10626ea018fb26116d3d21f.png'];

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          MascotFrames(frames, size: size, halo: kHalo45, ms: 1800),
          const SizedBox(height: 10),
          T(title, size: 17, w: 800, ls: -0.01, align: TextAlign.center),
          if (body != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: T(body!, size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
            ),
          ],
        ]),
      );
}
