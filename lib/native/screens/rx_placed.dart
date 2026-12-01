import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../kit/kit.dart';
import '../nav.dart';

/// Celebration after the order is placed; moves on to tracking by itself.
class RxPlacedScreen extends StatefulWidget {
  const RxPlacedScreen({super.key});

  @override
  State<RxPlacedScreen> createState() => _RxPlacedScreenState();
}

class _RxPlacedScreenState extends State<RxPlacedScreen> with TickerProviderStateMixin {
  late final AnimationController _go = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final AnimationController _conf = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    if (motionOff) {
      _go.value = 0.4;
      _pop.value = 1;
      return;
    }
    HapticFeedback.heavyImpact();
    Future<void>.delayed(const Duration(milliseconds: 160), HapticFeedback.mediumImpact);
    _pop.forward();
    _conf.repeat();
    _go.forward().whenComplete(() {
      if (mounted) replace(context, 'RxTrack');
    });
  }

  @override
  void dispose() {
    _go.dispose();
    _conf.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    const conf = [
      (0.10, Color(0xFFB4CCCB), 0.0, 8.0, 14.0),
      (0.22, Color(0xFF2C5A97), 0.4, 6.0, 10.0),
      (0.36, Color(0xFFE9C08F), 0.8, 8.0, 8.0),
      (0.52, kSapphire, 0.2, 6.0, 14.0),
      (0.66, Color(0xFFB4CCCB), 1.1, 8.0, 10.0),
      (0.78, Color(0xFF7FD3A8), 0.6, 6.0, 12.0),
      (0.90, Color(0xFF2C5A97), 1.4, 8.0, 8.0),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kBg,
        body: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.28),
                  radius: 1.0,
                  colors: [Colors.white, Color(0xFFF1F4F9), Color(0xFFE2E8F1)],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: 340,
                height: 340,
                child: Stack(alignment: Alignment.center, children: [
                  if (!motionOff)
                    AnimatedBuilder(
                      animation: _conf,
                      builder: (_, __) => Stack(children: [
                        for (final c in conf)
                          Builder(builder: (_) {
                            final v = ((_conf.value * 2.6 - c.$3) / 2.6) % 1;
                            return Positioned(
                              left: 340 * c.$1,
                              top: -10 + 340 * v,
                              child: Opacity(
                                opacity: (1 - v).clamp(0, 1),
                                child: Transform.rotate(
                                  angle: v * 4 * math.pi,
                                  child: Container(width: c.$4, height: c.$5, decoration: BoxDecoration(color: c.$2, borderRadius: BorderRadius.circular(2))),
                                ),
                              ),
                            );
                          }),
                      ]),
                    ),
                  Container(
                    width: 280,
                    height: 280,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0x7396B9F0), Color(0x0096B9F0)])),
                  ),
                  ScaleTransition(
                    scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
                    child: Bob(child: img('ab7bd33d805e0567099ee01071bae868.png', w: 270, h: 270)),
                  ),
                ]),
              ),
              Transform.translate(
                offset: const Offset(0, -30),
                child: FadeIn(
                  delay: const Duration(milliseconds: 250),
                  child: Column(children: [
                    const T('Order placed', size: 30, w: 800, ls: -0.025),
                    const SizedBox(height: 8),
                    const Rt([R('Papa’s medicines arrive '), R('today by 7:30 PM', w: 700, color: kInk)], size: 16, color: kBody),
                  ]),
                ),
              ),
            ]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: math.max(bottom, 14) + 34,
            child: Column(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: Container(
                  width: 120,
                  height: 4,
                  color: kChipLine,
                  alignment: Alignment.centerLeft,
                  child: AnimatedBuilder(
                    animation: _go,
                    builder: (_, __) => FractionallySizedBox(
                      widthFactor: _go.value,
                      child: Container(decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(2))),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Tap(
                onTap: () => replace(context, 'RxTrack'),
                child: const Padding(padding: EdgeInsets.all(6), child: T('Opening order tracking', size: 14, w: 700, color: kBody)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
