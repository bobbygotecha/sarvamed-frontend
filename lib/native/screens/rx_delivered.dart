import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/providers.dart';
import '../../dc/dc_bindings.dart' show dcLastOrderId;
import '../data/last_order.dart';
import '../kit/kit.dart';
import '../kit/svgs_data.dart';
import '../nav.dart';

class RxDeliveredScreen extends ConsumerStatefulWidget {
  const RxDeliveredScreen({super.key});

  @override
  ConsumerState<RxDeliveredScreen> createState() => _RxDeliveredScreenState();
}

class _RxDeliveredScreenState extends ConsumerState<RxDeliveredScreen> with TickerProviderStateMixin {
  int _stars = 0;
  final Set<String> _tags = {};
  late final AnimationController _conf = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    final id = dcLastOrderId;
    if (id != null) {
      ref.read(apiClientProvider).send('POST', '/_sim/orders/$id/status', body: {'status': 'delivered'}).catchError((_) => null);
    }
    if (motionOff) {
      _pop.value = 1;
      return;
    }
    HapticFeedback.heavyImpact();
    _pop.forward();
    _conf.repeat();
  }

  @override
  void dispose() {
    _conf.dispose();
    _pop.dispose();
    super.dispose();
  }

  void _done() {
    HapticFeedback.mediumImpact();
    if (_stars > 0) toast(context, 'Thanks for rating your delivery');
    go(context, 'Orders');
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final who = ref.watch(lastOrderProvider).valueOrNull?.who ?? 'Papa';
    const conf = [
      (0.10, Color(0xFFB4CCCB), 0.0, 8.0, 14.0),
      (0.22, Color(0xFF2C5A97), 0.4, 6.0, 10.0),
      (0.36, Color(0xFFE9C08F), 0.8, 8.0, 8.0),
      (0.52, kSapphire, 0.2, 6.0, 14.0),
      (0.66, Color(0xFFB4CCCB), 1.1, 8.0, 10.0),
      (0.78, Color(0xFF7FD3A8), 0.6, 6.0, 12.0),
      (0.90, Color(0xFF2C5A97), 1.4, 8.0, 8.0),
    ];
    const hints = ['Tap a star to rate', 'Sorry about that', 'Not great', 'Okay', 'Good', 'Loved it'];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kBg,
        body: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: Alignment(0, -0.44), radius: 1.0, colors: [Colors.white, Color(0xFFF1F4F9), Color(0xFFE2E8F1)], stops: [0, 0.45, 1]),
              ),
            ),
          ),
          Positioned(
            top: top + 18,
            right: 20,
            child: BackSquare(icon: const Sv('k4b8ed7', size: 20, color: kInk), onTap: () => go(context, 'Home')),
          ),
          Positioned(
            top: top + 40,
            left: 0,
            right: 0,
            child: Column(children: [
              SizedBox(
                width: 250,
                height: 230,
                child: Stack(alignment: Alignment.center, children: [
                  if (!motionOff)
                    AnimatedBuilder(
                      animation: _conf,
                      builder: (_, __) => Stack(children: [
                        for (final c in conf)
                          Builder(builder: (_) {
                            final v = ((_conf.value * 2.6 - c.$3) / 2.6) % 1;
                            return Positioned(
                              left: 250 * c.$1,
                              top: -10 + 240 * v,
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
                    width: 220,
                    height: 220,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0x7396B9F0), Color(0x0096B9F0)])),
                  ),
                  ScaleTransition(
                    scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
                    child: Bob(child: img('ab7bd33d805e0567099ee01071bae868.png', w: 210, h: 210)),
                  ),
                ]),
              ),
              Transform.translate(
                offset: const Offset(0, -6),
                child: Column(children: [
                  const T('Delivered', size: 26, w: 800, ls: -0.02),
                  const SizedBox(height: 4),
                  T('Handed to $who at 6:52 PM · 38 min early', size: 14, color: kBody),
                ]),
              ),
            ]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  padding: EdgeInsets.fromLTRB(22, 26, 22, bottom > 0 ? bottom : 24),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    gradient: const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [Color(0xF2FFFFFF), Color(0xD1FFFFFF)]),
                    border: Border.all(color: Colors.white),
                    boxShadow: [sh(0, -18, 40, const Color(0x1A10243E))],
                  ),
                  child: VStack(gap: 18, [
                    Column(children: [
                      const T('How was your delivery?', size: 17, w: 800),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        for (var i = 1; i <= 5; i++)
                          Tap(
                            scale: 0.8,
                            haptic: false,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              if (i == 5) HapticFeedback.mediumImpact();
                              setState(() => _stars = i);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                              child: AnimatedScale(
                                scale: i <= _stars ? 1.08 : 1,
                                duration: const Duration(milliseconds: 200),
                                curve: Curves.easeOutBack,
                                child: SvgPicture.string(
                                  i <= _stars ? kSvgs['k28075a']!.replaceAll('#FFFFFF', '#F2B544').replaceAll('#C3CEDD', '#E0A43A') : kSvgs['k28075a']!,
                                  width: 38,
                                  height: 38,
                                ),
                              ),
                            ),
                          ),
                      ]),
                      SizedBox(
                        height: 18,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: T(hints[_stars], key: ValueKey(_stars), size: 13, w: 700, color: kSub),
                        ),
                      ),
                    ]),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                      for (final t in const ['On time', 'Well packed', 'Polite partner', 'Correct medicines'])
                        Choice(
                          t,
                          selected: _tags.contains(t),
                          h: 36,
                          size: 13,
                          padX: 14,
                          onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t)),
                        ),
                    ]),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(18)),
                      child: HStack(gap: 12, [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                          child: const Center(child: Sv('kaac9a5', size: 19, color: kSapphire)),
                        ),
                        Expanded(
                          child: Rt([
                            const R('Refill reminder set\n', w: 700, color: kInk),
                            R('We’ll remind you on 23 Dec, 3 days before $who runs out'),
                          ], size: 13, lh: 1.45, color: const Color(0xFF2A3A52)),
                        ),
                      ]),
                    ),
                    PrimaryButton('Done', onTap: _done),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
