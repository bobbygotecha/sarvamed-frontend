import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/order.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// Celebration after the order is placed; moves on to tracking by itself.
class RxPlacedScreen extends ConsumerStatefulWidget {
  const RxPlacedScreen({super.key});

  @override
  ConsumerState<RxPlacedScreen> createState() => _RxPlacedScreenState();
}

class _RxPlacedScreenState extends ConsumerState<RxPlacedScreen> with TickerProviderStateMixin {
  late final AnimationController _go = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void initState() {
    super.initState();
    if (motionOff) {
      _go.value = 0.4;
      return;
    }
    HapticFeedback.heavyImpact();
    Future<void>.delayed(const Duration(milliseconds: 160), HapticFeedback.mediumImpact);
    _go.forward().whenComplete(() {
      if (mounted) replace(context, 'RxTrack');
    });
  }

  @override
  void dispose() {
    _go.dispose();
    super.dispose();
  }

  /// "#D0CFA906 · Pay ₹40 in cash at the door" on the live server.
  Widget _liveLine() {
    final id = lastOrderId;
    final o = id == null ? null : ref.watch(orderProvider(id)).valueOrNull;
    if (o == null) return const SizedBox(height: 22);
    final when = o.eta == null ? null : fmtTime(TimeOfDay.fromDateTime(o.eta!));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(children: [
        Rt([
          R('#${o.shortId}', w: 700, color: kInk),
          if (when != null) R(' · ${tr('arriving by')} $when'),
        ], size: 16, color: kBody, align: TextAlign.center),
        const SizedBox(height: 4),
        T(
            o.cash
                ? '${tr('Pay')} ${o.total} ${tr('in cash at the door')}'
                : (o.paymentStatus == 'paid' ? '${o.total} ${tr('paid')}' : o.total),
            size: 14,
            color: kSub,
            align: TextAlign.center),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kBg,
        body: Stack(children: [
          SoftBackdrop(centerY: 0.36),
          Positioned.fill(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Celebration(size: 270, width: 340, height: 340),
              Transform.translate(
                offset: const Offset(0, -30),
                child: FadeIn(
                  delay: const Duration(milliseconds: 250),
                  child: Column(children: [
                    const T('Order placed', size: 30, w: 800, ls: -0.025),
                    const SizedBox(height: 8),
                    if (ref.watch(sampleModeProvider))
                      const Rt([R('Papa’s medicines arrive '), R('today by 7:30 PM', w: 700, color: kInk)], size: 16, color: kBody)
                    else
                      _liveLine(),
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
