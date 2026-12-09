import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../kit/kit.dart';
import '../kit/svgs_data.dart';

/// Piecewise keyframes like CSS @keyframes: [stops] are (time 0–1, value);
/// each segment eases out.
double _kf(double t, List<(double, double)> stops, {Curve curve = Curves.easeOut}) {
  if (t <= stops.first.$1) return stops.first.$2;
  for (var i = 1; i < stops.length; i++) {
    final (t1, v1) = stops[i];
    if (t <= t1) {
      final (t0, v0) = stops[i - 1];
      final k = t1 == t0 ? 1.0 : curve.transform(((t - t0) / (t1 - t0)).clamp(0, 1));
      return v0 + (v1 - v0) * k;
    }
  }
  return stops.last.$2;
}

/// The four parts of the wordmark: सर्व, the two pill halves, Med.
List<String> _wordmarkParts() {
  final svg = kSvgs['ka5bb07']!;
  final open = svg.substring(0, svg.indexOf('>') + 1);
  final parts = <String>[];
  var i = svg.indexOf('>') + 1;
  while (true) {
    final start = svg.indexOf('<g', i);
    if (start < 0) break;
    var depth = 0, j = start;
    while (j < svg.length) {
      if (svg.startsWith('<g', j) && (svg[j + 2] == '>' || svg[j + 2] == ' ')) depth++;
      if (svg.startsWith('</g>', j)) {
        depth--;
        if (depth == 0) {
          j += 4;
          break;
        }
      }
      j++;
    }
    parts.add('$open${svg.substring(start, j)}</svg>');
    i = j;
  }
  return parts;
}

/// The brand moment: Swara lands, the pill snaps together, the words
/// arrive, then on to sign-in or home. Tap anywhere to skip.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000));
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  final List<Timer> _beats = [];
  final _parts = _wordmarkParts();
  bool _left = false;

  @override
  void initState() {
    super.initState();
    // Someone already signed in sees the brand for a moment, not six seconds.
    final quick = ref.read(authStateProvider).signedIn;
    if (motionOff) {
      _t.value = 0.6;
      _beats.add(Timer(Duration(milliseconds: quick ? 700 : 5400), _leave));
      return;
    }
    _t.forward();
    _loop.repeat();
    void beat(int ms, VoidCallback f) => _beats.add(Timer(Duration(milliseconds: ms), f));
    beat(950, HapticFeedback.lightImpact); // Swara lands
    beat(1300, HapticFeedback.selectionClick);
    beat(2050, HapticFeedback.mediumImpact); // the pill closes
    beat(2600, HapticFeedback.lightImpact); // the words arrive
    beat(3200, HapticFeedback.selectionClick);
    beat(5200, HapticFeedback.lightImpact);
    beat(5400, _leave);
    if (quick) beat(1100, _leave);
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    context.go(ref.read(authStateProvider).signedIn ? '/home' : '/login');
  }

  @override
  void dispose() {
    for (final b in _beats) {
      b.cancel();
    }
    _t.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final h = MediaQuery.sizeOf(context).height;
    // the design is 390 × 844; centre it vertically on taller or shorter phones
    final oy = (h - 844) / 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Semantics(
        button: true,
        label: tr('SarvaMed, tap to continue'),
        child: GestureDetector(
          onTap: _leave,
          child: Scaffold(
            backgroundColor: kNavy,
            body: AnimatedBuilder(
              animation: Listenable.merge([_t, _loop]),
              builder: (context, _) {
                final t = _t.value;
                final fade = _kf(t, const [(0, 1), (0.88, 1), (0.96, 0)]);
                final botY = _kf(t, const [(0, 60), (0.06, 60), (0.16, -10), (0.21, 0)]) + _kf(t, const [(0.88, 0), (0.96, -12)]);
                final botS =
                    _kf(t, const [(0, 0.6), (0.06, 0.6), (0.16, 1.06), (0.21, 0.98), (0.25, 1)]) * _kf(t, const [(0.88, 1), (0.96, 0.96)]);
                final botO = _kf(t, const [(0, 0), (0.06, 0), (0.16, 1)]) * fade;
                final bob = (_loop.value * 2 % 1);
                final bobY = -7 * Curves.easeInOut.transform(bob < 0.5 ? bob * 2 : 2 - bob * 2);
                final pill = _kf(t, const [(0, 1), (0.22, 1), (0.34, 0)], curve: Curves.easeOutBack);
                final pillO = _kf(t, const [(0, 0), (0.22, 0), (0.27, 1)]) * fade;
                final words = _kf(t, const [(0, 1), (0.33, 1), (0.43, 0)], curve: Curves.easeOutCubic);
                final wordsO = _kf(t, const [(0, 0), (0.33, 0), (0.43, 1)]) * fade;
                const k = 272 / 408.9; // wordmark user units → points
                Widget part(int i, Offset d, double o) => Opacity(
                      opacity: o.clamp(0, 1),
                      child: Transform.translate(offset: d * k, child: SvgPicture.string(_parts[i], width: 272, height: 82)),
                    );
                Widget twinkle(double x, double y, double s, String id, double delay) {
                  final p = ((_loop.value * 2 - delay / 1.8) % 1 + 1) % 1;
                  final v = Curves.easeInOut.transform(p < 0.5 ? p * 2 : 2 - p * 2);
                  return Positioned(
                    left: x,
                    top: y,
                    child: Opacity(opacity: v, child: Transform.scale(scale: 0.4 + 0.6 * v, child: Sv(id, size: s))),
                  );
                }

                return Stack(children: [
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(center: Alignment(0, 1), radius: 1.0, colors: [kSapphire, kSapphire00], stops: [0, 0.6]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (w - 390) / 2,
                    top: oy,
                    width: 390,
                    height: 844,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Positioned(
                        left: 195 - 210,
                        top: 330 - 210,
                        child: Opacity(
                          opacity: _kf(t, const [(0, 0), (0.12, 1), (0.88, 1), (1, 0)]),
                          child: Transform.scale(
                            scale: _kf(t, const [(0, 0.6), (0.12, 1), (0.88, 1), (1, 1.05)]),
                            child: Container(
                              width: 420,
                              height: 420,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(colors: [Color(0x6B3E8E8A), Color(0x1F3E8E8A), kInk00], stops: [0, 0.55, 1]),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 195 - 125,
                        top: 330 - 125,
                        child: Opacity(
                          opacity: _kf(t, const [(0, 0), (0.06, 0), (0.16, 0.55), (0.40, 0)]),
                          child: Transform.scale(
                            scale: _kf(t, const [(0, 0.7), (0.06, 0.7), (0.40, 1.5)]),
                            child: Container(
                                width: 250,
                                height: 250,
                                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal, width: 2))),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Opacity(
                          opacity: _kf(t, const [(0, 0), (0.18, 0), (0.26, 1)], curve: Curves.linear) * fade,
                          child: Stack(children: [
                            twinkle(84, 220, 18, 'k15399b', 0),
                            twinkle(290, 250, 14, 'k9fe4af', 0.6),
                            twinkle(270, 395, 20, 'k15399b', 1.1),
                            twinkle(96, 410, 12, 'k9fe4af', 0.3),
                            twinkle(196, 175, 10, 'kcd9c15', 0.9),
                          ]),
                        ),
                      ),
                      Positioned(
                        left: 70,
                        top: 205,
                        child: Opacity(
                          opacity: botO.clamp(0, 1),
                          child: Transform.translate(
                            offset: Offset(0, botY),
                            child: Transform.scale(
                              scale: botS,
                              child: Transform.translate(
                                offset: Offset(0, bobY),
                                child: Transform.rotate(
                                    angle: bobY / 7 * -0.026, child: img('1a667929f10626ea018fb26116d3d21f.png', w: 250, h: 250)),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 500,
                        child: Column(children: [
                          SizedBox(
                            width: 272,
                            height: 82,
                            child: Stack(children: [
                              part(0, Offset(24 * words, 0), wordsO),
                              part(1, Offset(-58 * pill, 45 * pill), pillO),
                              part(2, Offset(58 * pill, -45 * pill), pillO),
                              part(3, Offset(-24 * words, 0), wordsO),
                            ]),
                          ),
                          const SizedBox(height: 16),
                          Opacity(
                            opacity: (_kf(t, const [(0, 0), (0.44, 0), (0.53, 1)]) * fade).clamp(0, 1),
                            child: Transform.translate(
                              offset: Offset(0, _kf(t, const [(0, 10), (0.44, 10), (0.53, 0)])),
                              child: const T('Care for everyone you love', size: 16, w: 600, ls: 0.01, color: kTeal),
                            ),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                  Positioned(
                    left: (w - 120) / 2,
                    bottom: 86,
                    child: Opacity(
                      opacity: _kf(t, const [(0, 0), (0.48, 0), (0.53, 1), (0.90, 1), (0.97, 0)], curve: Curves.linear),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: Container(
                          width: 120,
                          height: 4,
                          color: kWhite14,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: _kf(t, const [(0, 0), (0.5, 0), (0.86, 1)], curve: Curves.easeInOut),
                            child: Container(
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(2), gradient: const LinearGradient(colors: [kCareTeal, kTeal]))),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 38,
                    child: T('PHARMACIST VERIFIED · FAMILY HEALTH', size: 12, w: 600, ls: 0.14, color: kWhite45, align: TextAlign.center),
                  ),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }
}
