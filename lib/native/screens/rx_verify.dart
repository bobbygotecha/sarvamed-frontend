import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/order.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// Waiting for the pharmacist. The steps move on by themselves; once the
/// cart is ready the button takes you to it.
class RxVerifyScreen extends ConsumerStatefulWidget {
  const RxVerifyScreen({super.key});

  @override
  ConsumerState<RxVerifyScreen> createState() => _RxVerifyScreenState();
}

class _RxVerifyScreenState extends ConsumerState<RxVerifyScreen> with TickerProviderStateMixin {
  int _step = 1; // index of the active step
  Timer? _timer;
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  late final AnimationController _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final AnimationController _frames = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  late final bool _live = !ref.read(sampleModeProvider);
  String _sentAt = '';

  /// The order as the server last said (live only).
  OrderInfo? _order;
  bool _left = false;

  List<(String, String, String)> get _steps => _live
      ? [
          ('k161a69', 'Prescription received', _sentAt.isEmpty ? 'Sent' : '${tr('Sent at')} $_sentAt'),
          ('k4edfd6', 'Pharmacist reviewing', 'A licensed pharmacist'),
          ('k34422d', 'Checking stock and prices', 'At a store near you'),
          ('k4e802e', 'Price ready', 'We’ll notify you'),
        ]
      : _sampleSteps;

  static const _sampleSteps = [
    ('k161a69', 'Prescription received', 'Sent at 4:08 PM'),
    ('k4edfd6', 'Pharmacist reviewing', 'Priya N., B.Pharm'),
    ('k34422d', 'Checking stock and prices', 'Koramangala store'),
    ('k4e802e', 'Cart ready', 'We’ll notify you'),
  ];

  @override
  void initState() {
    super.initState();
    if (!motionOff) {
      _spin.repeat();
      _sweep.repeat(reverse: true);
      _frames.repeat();
    }
    if (_live) {
      _poll();
      _timer = Timer.periodic(const Duration(seconds: 5), (_) => _poll());
      return;
    }
    if (!motionOff) {
      _timer = Timer.periodic(const Duration(seconds: 5), (t) {
        if (!mounted) return;
        if (_step >= 4) {
          t.cancel();
          return;
        }
        setState(() => _step++);
        _step == 4 ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
      });
    }
  }

  /// Follows the order on the server: reviewing → checking stock → priced.
  Future<void> _poll() async {
    final id = lastOrderId;
    if (id == null || _left) return;
    try {
      final o = OrderInfo.fromJson(await ref.read(apiClientProvider).getMap('/orders/$id'));
      if (!mounted || _left) return;
      final c = o.createdAt;
      final step = switch (o.status) { 'uploaded' => 1, 'verified' => 2, _ => 4 };
      if (o.status == 'rejected') {
        _left = true;
        HapticFeedback.heavyImpact();
        replace(context, 'RxRejected');
        return;
      }
      if (const ['cancelled', 'declined'].contains(o.status)) {
        _left = true;
        replace(context, 'OrderDetail');
        return;
      }
      if (step != _step && step == 4) HapticFeedback.heavyImpact();
      setState(() {
        _step = step;
        _order = o;
        if (c != null) _sentAt = fmtTime(TimeOfDay.fromDateTime(c));
      });
      if (step == 4) _timer?.cancel();
    } catch (_) {
      // Offline for a moment: the next tick tries again.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _spin.dispose();
    _sweep.dispose();
    _frames.dispose();
    super.dispose();
  }

  /// "3 medicines · ₹420" once the pharmacy has priced the order.
  String? _priceLine() {
    final o = _order;
    if (o == null) return null;
    final n = o.items.where((l) => l.status != 'unavailable').length;
    if (n == 0) return null;
    return '${n == 1 ? tr('1 medicine') : '$n ${tr('medicines')}'} · ${o.total}';
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final done = _step >= 4;
    final left = _live
        ? (_step >= 4 ? 'Done' : 'Usually about 10 minutes')
        : switch (_step) { 1 => 'About 6 min left', 2 => 'About 3 min left', 3 => 'Almost there', _ => 'Done' };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kBg,
        body: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.52),
                  radius: 1.0,
                  colors: [Colors.white, kCloud, kBorder],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
          glow(top: top + 260, left: -120, size: 340, color: kHaloSoft70),
          glow(top: top + 120, right: -140, size: 360, color: kTeal45),
          // the scanning orb with Swara
          Positioned(
            top: top + 74,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 196,
                height: 196,
                child: Stack(clipBehavior: Clip.none, children: [
                  const Positioned.fill(
                      child: Dashed(circle: true, stroke: 1, color: kSapphire18, dash: 3.4, gap: 3.4, child: SizedBox.expand())),
                  AnimatedBuilder(
                    animation: _spin,
                    builder: (_, child) => Transform.rotate(angle: _spin.value * 2 * math.pi, child: child),
                    child: Stack(clipBehavior: Clip.none, children: [
                      Positioned(
                        top: -5,
                        left: 93,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: kAzure,
                            boxShadow: [sh(0, 0, 0, kAzure15, spread: 4)],
                          ),
                        ),
                      ),
                      Positioned.fill(left: 18, top: 18, right: 18, bottom: 18, child: CustomPaint(painter: _Arc())),
                      const SizedBox(width: 196, height: 196),
                    ]),
                  ),
                  Center(
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [kHalo45, kHalo00]),
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Bob(
                        dy: 6,
                        child: AnimatedBuilder(
                          animation: _frames,
                          builder: (_, __) {
                            const f = [
                              '8e87d77bd9935fe9245a22fa339f1f3f.png',
                              'd85e4e1c6529a3622d2042204de59656.png',
                              '3569b2ad85c2b6a29ab8c99e860d5442.png'
                            ];
                            return img(f[(_frames.value * 3).floor() % 3], w: 176, h: 176);
                          },
                        ),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _sweep,
                    builder: (_, __) => Positioned(
                      left: 40,
                      right: 40,
                      top: 30 + 136 * Curves.easeInOut.transform(_sweep.value),
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: const LinearGradient(colors: [kAzure00, kAzure, kAzure00]),
                          boxShadow: [sh(0, 0, 16, kAzure60)],
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          Positioned(
            top: top + 18,
            left: 20,
            right: 20,
            child: Row(children: [
              BackSquare(icon: const Sv('k00325b', size: 20, color: kInk), onTap: () => back(context)),
              const Spacer(),
              Container(
                height: 34,
                padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
                decoration: BoxDecoration(
                  color: kWhite85,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white),
                  boxShadow: [sh(0, 6, 16, kInk07)],
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Sv('kb2193c', size: 14, color: kInk2),
                  SizedBox(width: 6),
                  T('Private to pharmacists', size: 13, w: 700, color: kInk2),
                ]),
              ),
              const Spacer(),
              BackSquare(icon: const Sv('k68cde8', size: 20, color: kInk), onTap: () => go(context, 'Help')),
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
                  padding: EdgeInsets.fromLTRB(22, 30, 22, bottom > 0 ? bottom + 4 : 24),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    gradient: const LinearGradient(
                      begin: Alignment(-0.3, -1),
                      end: Alignment(0.3, 1),
                      colors: [kWhite94, kWhite80],
                    ),
                    border: const Border(
                        top: BorderSide(color: Colors.white),
                        left: BorderSide(color: Colors.white),
                        right: BorderSide(color: Colors.white)),
                    boxShadow: [sh(0, -18, 40, kInk10)],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: T(done ? (_live ? 'Your price is ready' : 'Your cart is ready') : 'Checking your prescription',
                          key: ValueKey(done), size: 24, w: 800, lh: 1.2, ls: -0.02),
                    ),
                    const SizedBox(height: 6),
                    T(
                      done
                          ? (_live ? 'A pharmacist checked your prescription. See the price and pay.' : 'Priya checked every medicine. Review your cart and pay.')
                          : 'A licensed pharmacist is on it. We’ll notify you when it’s done.',
                      size: 14,
                      lh: 1.45,
                      color: kBody,
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      for (var i = 0; i < 4; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(child: _bar(i)),
                      ],
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      T('Step ${math.min(_step + 1, 4)} of 4', size: 12, w: 700, color: kSub),
                      const Spacer(),
                      T(left, size: 12, w: 700, color: kSub),
                    ]),
                    const SizedBox(height: 18),
                    for (var i = 0; i < 4; i++) _row(i),
                    const SizedBox(height: 22),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: done
                          ? PrimaryButton(_live ? 'See the price' : 'View your cart',
                              key: const ValueKey('cart'), trailingArrow: true, onTap: () => go(context, _live ? 'RxQuote' : 'RxCart'))
                          : SecondaryButton('Continue browsing',
                              key: const ValueKey('browse'), height: 56, onTap: () => go(context, 'Home')),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _bar(int i) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: Container(
          height: 6,
          color: kBorder,
          child: i == _step
              ? const Shimmer(height: 6, base: kAzure00, peak: kAzure)
              : AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.centerLeft,
                  widthFactor: i < _step ? 1 : 0,
                  child: Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [kAzure, kSapphire]))),
                ),
        ),
      );

  Widget _row(int i) {
    final s = _steps[i];
    final doneStep = i < _step;
    final active = i == _step && !doneStep;
    final future = !doneStep && !active;
    return SizedBox(
      height: 68,
      child: Stack(clipBehavior: Clip.none, children: [
        if (i < 3)
          Positioned(
            left: 21,
            top: 58,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: Container(
                width: 2,
                height: 20,
                color: kBorder,
                alignment: Alignment.topCenter,
                child: AnimatedContainer(duration: const Duration(milliseconds: 500), height: doneStep ? 20 : 0, color: kGreen),
              ),
            ),
          ),
        Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: future ? kBg : kBlueTint,
              gradient:
                  active ? const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kAzure, kSapphire]) : null,
              boxShadow: active ? activeShadow : const [],
            ),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              Sv(s.$1, size: 20, color: active ? Colors.white : (future ? kFaint : kSapphire)),
              if (active) const Positioned.fill(child: _Halo()),
              if (doneStep)
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: FadeIn(
                    dy: 0,
                    ms: 300,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: kGreen, border: Border.all(color: Colors.white, width: 2)),
                      child: const Center(child: Sv('kc03364', size: 11, color: Colors.white)),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(s.$2, size: 15, w: 700, color: future ? kMuted : kInk),
              const SizedBox(height: 2),
              Row(children: [
                if (i == 1 && !_live) ...[
                  const Initials('PN',
                      size: 20,
                      fontSize: 9,
                      fg: Colors.white,
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire])),
                  const SizedBox(width: 6),
                ],
                T(i == 3 && doneStep ? (_live ? _priceLine() ?? s.$3 : '4 medicines · ₹590') : s.$3, size: 13, color: future ? kFaint : kSub),
              ]),
            ]),
          ),
          if (active)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(999)),
              child: const T('Now', size: 12, w: 800, color: kAzure),
            )
          else if (doneStep)
            T(i == 0 ? (_live ? (_sentAt.isEmpty ? 'Done' : _sentAt) : '4:08 PM') : 'Done', size: 12, w: 800, color: kMuted),
        ]),
      ]),
    );
  }
}

class _Halo extends StatefulWidget {
  const _Halo();
  @override
  State<_Halo> createState() => _HaloState();
}

class _HaloState extends State<_Halo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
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
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Transform.scale(
          scale: 1 + 0.25 * _c.value,
          child: Opacity(
            opacity: motionOff ? 0 : (1 - _c.value) * 0.8,
            child:
                Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kAzure, width: 2))),
          ),
        ),
      );
}

class _Arc extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect.deflate(1), -math.pi * 0.75, math.pi / 2, false, p..color = kAzure45);
    canvas.drawArc(rect.deflate(1), -math.pi * 0.25, math.pi / 2, false, p..color = kAzure12);
  }

  @override
  bool shouldRepaint(_Arc old) => false;
}
