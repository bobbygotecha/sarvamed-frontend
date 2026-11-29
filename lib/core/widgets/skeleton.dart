import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Drives every [SkeletonBox] below it from one 1.2s shimmer loop.
class SkeletonScope extends StatefulWidget {
  const SkeletonScope({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonScope> createState() => _SkeletonScopeState();
}

class _SkeletonScopeState extends State<SkeletonScope> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: SmMotion.skeletonCycle);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !SmMotion.reduced(context)) {
      _started = true;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SkeletonAnim(animation: _c, child: widget.child);
}

class _SkeletonAnim extends InheritedWidget {
  const _SkeletonAnim({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_SkeletonAnim old) => animation != old.animation;
}

/// A grey placeholder block. [dark] is for blocks on the dark hero band.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 12,
    this.dark = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SkeletonAnim>();
    final base = dark ? const Color(0x14FFFFFF) : SmColors.skeletonBase;
    final light = dark ? const Color(0x2EFFFFFF) : SmColors.background;
    final box = SizedBox(width: width, height: height);
    if (scope == null) {
      return DecoratedBox(
        decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(radius)),
        child: box,
      );
    }
    return AnimatedBuilder(
      animation: scope.animation,
      builder: (context, child) {
        final t = scope.animation.value * 2 - 1;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment(-3 + t * 2, 0),
              end: Alignment(1 + t * 2, 0),
              colors: [base, light, base],
              stops: const [0, 0.45, 0.9],
            ),
          ),
          child: child,
        );
      },
      child: box,
    );
  }
}
