import 'dart:async';
import 'dart:ui' show ImageFilter, PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/session.dart';

import '../../core/providers.dart';
import '../data/last_order.dart';
import '../data/order.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'delivery_code.dart';

/// Live tracking: [riding] false is "Packing", true is "On the way" with the
/// rider moving along the route. Each stage moves on by itself.
class RxTrackScreen extends ConsumerStatefulWidget {
  const RxTrackScreen({super.key, this.riding = false});
  final bool riding;

  @override
  ConsumerState<RxTrackScreen> createState() => _RxTrackScreenState();
}

class _RxTrackScreenState extends ConsumerState<RxTrackScreen> with TickerProviderStateMixin {
  late final AnimationController _ride = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  late final AnimationController _ping = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  Timer? _next;
  Timer? _poll;
  bool get _live => !ref.read(sampleModeProvider);
  static final PathMetric _route = (Path()
        ..moveTo(92, 150)
        ..lineTo(92, 214)
        ..lineTo(196, 214)
        ..lineTo(196, 300)
        ..lineTo(300, 300)
        ..lineTo(300, 318))
      .computeMetrics()
      .first;

  @override
  void initState() {
    super.initState();
    if (_live) {
      // Real order: follow what the server says. No timers, no pretend rider.
      _ping.repeat();
      _check();
      _poll = Timer.periodic(const Duration(seconds: 8), (_) => _check());
      return;
    }
    if (widget.riding) {
      final id = lastOrderId;
      if (id != null && ref.read(sampleModeProvider)) {
        ref.read(apiClientProvider).send('POST', '/_sim/orders/$id/status', body: {'status': 'out_for_delivery'}).catchError((_) => null);
      }
    }
    if (motionOff) {
      _ride.value = 0.35;
      return;
    }
    _ping.repeat();
    if (widget.riding) {
      _ride.forward().whenComplete(() {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        replace(context, 'RxDelivered');
      });
    } else {
      _next = Timer(const Duration(seconds: 9), () {
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        replace(context, 'RxOnTheWay');
      });
    }
  }

  /// Asks the server where the order is, and moves to the matching screen.
  Future<void> _check() async {
    final id = lastOrderId;
    if (id == null || !mounted) return;
    try {
      final o = await ref.refresh(orderProvider(id).future);
      if (!mounted) return;
      switch (o.status) {
        case 'delivered':
          _poll?.cancel();
          HapticFeedback.heavyImpact();
          replace(context, 'RxDelivered');
        case 'out_for_delivery':
          // On the road the order page follows the real rider (its live
          // card); this page's map is only a picture.
          _poll?.cancel();
          HapticFeedback.mediumImpact();
          replace(context, 'OrderDetail');
        case 'cancelled' || 'rejected' || 'declined':
          _poll?.cancel();
          replace(context, 'OrderDetail');
      }
    } catch (_) {
      // Keep what's on screen; the next check tries again.
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _next?.cancel();
    _ride.dispose();
    _ping.dispose();
    super.dispose();
  }

  @override
  // A map with a fixed-height sheet: text keeps its designed size here.
  Widget build(BuildContext context) => TextCap(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final live = _live;
    final o = ref.watch(lastOrderProvider).valueOrNull ?? (live ? const LastOrder.blank() : const LastOrder());
    final info = (live && lastOrderId != null) ? ref.watch(orderProvider(lastOrderId!)).valueOrNull : null;
    final riding = widget.riding;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kBg,
        body: Stack(children: [
          // map
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 470 + top,
            child: ColoredBox(
              color: kBorderSoft,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 390,
                  height: 470,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Sv(riding ? 'kc03010' : 'k5c8161', w: 390, h: 470),
                    if (!riding)
                      Positioned(
                        left: 92 - 70,
                        top: 150 - 54,
                        width: 140,
                        child: Column(children: [
                          Container(
                            height: 30,
                            padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
                            decoration: BoxDecoration(
                                color: kSapphire, borderRadius: BorderRadius.circular(999), boxShadow: [sh(0, 8, 18, kSapphire35)]),
                            child: const Row(mainAxisSize: MainAxisSize.min, children: [
                              CircleAvatar(radius: 10, backgroundColor: kWhite18, child: Sv('k48cdc4', size: 12, color: Colors.white)),
                              SizedBox(width: 6),
                              T('Packing here', size: 12, w: 700, color: Colors.white),
                            ]),
                          ),
                          Container(width: 2, height: 10, color: kSapphire),
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                              AnimatedBuilder(
                                animation: _ping,
                                builder: (_, __) => Transform.scale(
                                  scale: 1 + 1.6 * _ping.value,
                                  child: Opacity(
                                    opacity: motionOff ? 0 : 1 - _ping.value,
                                    child: Container(decoration: const BoxDecoration(shape: BoxShape.circle, color: kSapphire40)),
                                  ),
                                ),
                              ),
                              _dot(),
                            ]),
                          ),
                        ]),
                      )
                    else
                      Positioned(left: 85, top: 143, child: _dot()),
                    Positioned(
                      left: 280,
                      top: 300,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [sh(0, 8, 18, kInk18)]),
                        child: const Center(child: Sv('k29c1e5', size: 19, color: kSapphire)),
                      ),
                    ),
                    if (riding && !live)
                      AnimatedBuilder(
                        animation: _ride,
                        builder: (_, __) {
                          final t = _route.getTangentForOffset(_route.length * Curves.easeInOutSine.transform(_ride.value))!;
                          return Positioned(
                            left: t.position.dx - 22,
                            top: t.position.dy - 22,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: kSapphire,
                                border: Border.all(color: Colors.white, width: 3),
                                boxShadow: [sh(0, 10, 22, kSapphire45)],
                              ),
                              child: const Center(child: Sv('k81ef9d', size: 20, color: Colors.white)),
                            ),
                          );
                        },
                      ),
                  ]),
                ),
              ),
            ),
          ),
          Positioned(
            top: top + 18,
            left: 20,
            right: 20,
            child: Row(children: [
              _square('k09c17d', () => go(context, 'Home')),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: kWhite92, borderRadius: BorderRadius.circular(14), boxShadow: floatShadow),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(o.id.isEmpty ? 'Your order' : 'Order #${o.id}', size: 14, w: 800),
                    if (o.summary.isNotEmpty) T(o.summary, size: 12, color: kSub),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              _square('k68cde8', () => go(context, 'Help')),
            ]),
          ),
          // sheet
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 444 + bottom,
            child: FadeIn(
              dy: 40,
              ms: 600,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Container(
                    padding: EdgeInsets.fromLTRB(22, 26, 22, bottom > 0 ? bottom + 4 : 24),
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                      gradient: const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [kWhite97, kWhite90]),
                      boxShadow: [sh(0, -18, 40, kInk10)],
                    ),
                    child: riding ? (live ? _liveRiding(o, info) : _ridingSheet()) : (live ? _livePacking(o, info) : _packingSheet(o)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _dot() => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(shape: BoxShape.circle, color: kSapphire, border: Border.all(color: Colors.white, width: 3)),
      );

  Widget _square(String icon, VoidCallback onTap) => Tap(
        scale: 0.92,
        label: iconLabel(icon),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: floatShadow),
          child: Center(child: Sv(icon, size: 20, color: kInk)),
        ),
      );

  Widget _round(String icon, {bool filled = false, VoidCallback? onTap}) => Tap(
        scale: 0.9,
        label: iconLabel(icon) ?? (icon == 'k011c5f' ? 'Call' : null),
        onTap: onTap ?? () => toast(context, 'Calling…'),
        child: MinTap(child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? kSapphire : Colors.white,
            boxShadow: filled ? const [] : [sh(0, 4, 10, kInk06)],
          ),
          child: Center(child: Sv(icon, size: 18, color: filled ? Colors.white : kSapphire)),
        )),
      );

  Widget _packingSheet(LastOrder o) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T('ARRIVING TODAY BY', size: 12, w: 700, ls: 0.14, color: kSub),
              SizedBox(height: 4),
              Rt([R('7:30'), R(' PM', size: 20)], size: 34, w: 800, ls: -0.03),
            ]),
          ),
          const Pill('On time',
              bg: kGreenTint, fg: kGreen, size: 13, w: 800, h: 32, padX: 12, icon: Sv('k4bdee8', size: 14, color: kGreen)),
        ]),
        const SizedBox(height: 10),
        Wrap(children: [
          const T('Your medicines are being packed at our ', size: 14, lh: 1.45, color: kBody),
          T(ref.read(sampleModeProvider) ? 'Koramangala pharmacy' : 'partner pharmacy', size: 14, lh: 1.45, w: 700, color: kInk),
          const T('.', size: 14, lh: 1.45, color: kBody),
        ]),
        const SizedBox(height: 22),
        const _Stages(done: 1),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(18)),
          child: HStack(gap: 12, [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [sh(0, 4, 10, kInk06)]),
              child: const Center(child: Sv('k1925c7', size: 21, color: kSapphire)),
            ),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Delivery partner', size: 15, w: 700),
                T('Assigned once your order is packed', size: 13, color: kSub),
              ]),
            ),
            _round('k011c5f', onTap: () => toast(context, 'Calling the Koramangala store…')),
          ]),
        ),
        const Spacer(),
        Tap(
          scale: 0.99,
          onTap: () => go(context, 'OrderDetail'),
          child: Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const T('Order details', size: 15, w: 700),
                  T(o.forLine, size: 13, color: kSub, maxLines: 1, ellipsis: true),
                ]),
              ),
              const Sv('k619d45', size: 18, color: kMuted),
            ]),
          ),
        ),
      ]);

  /// "7:30 PM" for a time.
  static String _clock12(DateTime t) => '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';

  Widget _liveHead(OrderInfo? info, {required String idle}) {
    final eta = info?.eta;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          T(eta == null ? 'RIGHT NOW' : 'ESTIMATED ARRIVAL', size: 12, w: 700, ls: 0.14, color: kSub),
          const SizedBox(height: 4),
          if (eta == null) T(idle, size: 28, w: 800, ls: -0.03) else T(_clock12(eta), size: 34, w: 800, ls: -0.03),
        ]),
      ),
    ]);
  }

  Widget _detailsLink(LastOrder o) => Tap(
        scale: 0.99,
        onTap: () => go(context, 'OrderDetail'),
        child: Container(
          padding: const EdgeInsets.only(top: 14),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const T('Order details', size: 15, w: 700),
                if (o.forLine.isNotEmpty) T(o.forLine, size: 13, color: kSub, maxLines: 1, ellipsis: true),
              ]),
            ),
            const Sv('k619d45', size: 18, color: kMuted),
          ]),
        ),
      );

  /// The delivery partner, with a call button.
  Widget _personRow(String name, String sub, String mobile, String icon) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(18)),
        child: HStack(gap: 12, [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [sh(0, 4, 10, kInk06)]),
            child: Center(child: Sv(icon, size: 21, color: kSapphire)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(name, size: 15, w: 700, maxLines: 1, ellipsis: true),
              T(sub, size: 13, color: kSub),
            ]),
          ),
          if (mobile.isNotEmpty) _round('k011c5f', onTap: () => call(mobile)),
        ]),
      );

  /// The pharmacy handling the order, with a call button when it has a number.
  Widget _storeRow(OrderInfo? info, String sub) {
    final name = '${info?.store?['name'] ?? ''}';
    final mobile = '${info?.store?['mobile'] ?? ''}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(18)),
      child: HStack(gap: 12, [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [sh(0, 4, 10, kInk06)]),
          child: const Center(child: Sv('k1925c7', size: 21, color: kSapphire)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(name.isEmpty ? 'Your pharmacy' : name, size: 15, w: 700, maxLines: 1, ellipsis: true),
            T(sub, size: 13, color: kSub),
          ]),
        ),
        if (mobile.isNotEmpty) _round('k011c5f', onTap: () => call(mobile)),
      ]),
    );
  }

  Widget _livePacking(LastOrder o, OrderInfo? info) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _liveHead(info, idle: 'Being packed'),
        const SizedBox(height: 10),
        const T('Your medicines are being packed by the pharmacy. This page updates by itself.', size: 14, lh: 1.45, color: kBody),
        const SizedBox(height: 22),
        const _Stages(done: 1),
        const SizedBox(height: 22),
        _storeRow(info, 'Packing your order'),
        if (info != null) ...[const SizedBox(height: 12), DeliveryCodeCard(info)],
        const Spacer(),
        _detailsLink(o),
      ]);

  Widget _liveRiding(LastOrder o, OrderInfo? info) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _liveHead(info, idle: 'On the way'),
        const SizedBox(height: 10),
        const T('Your order has left the pharmacy. We’ll tell you the moment it’s delivered.', size: 14, lh: 1.45, color: kBody),
        const SizedBox(height: 20),
        const _Stages(done: 2),
        const SizedBox(height: 20),
        if ('${info?.partner?['name'] ?? ''}'.isNotEmpty)
          _personRow('${info!.partner!['name']}', 'Your delivery partner', '${info.partner!['mobile'] ?? ''}', 'kd66577')
        else
          _storeRow(info, 'Your pharmacy'),
        if (info != null) ...[const SizedBox(height: 12), DeliveryCodeCard(info)],
        const Spacer(),
        _detailsLink(o),
      ]);

  Widget _ridingSheet() => AnimatedBuilder(
        animation: _ride,
        builder: (_, __) {
          final mins = (12 * (1 - _ride.value)).ceil().clamp(1, 12);
          final km = (3.0 * (1 - _ride.value)).clamp(0.1, 3.0).toStringAsFixed(1);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const T('ARRIVING IN', size: 12, w: 700, ls: 0.14, color: kSub),
                  const SizedBox(height: 4),
                  Rt([R('$mins'), const R(' min', size: 20)], size: 34, w: 800, ls: -0.03),
                ]),
              ),
              Pill('$km km away', size: 13, w: 800, h: 32, padX: 12, icon: const Sv('kd66577', size: 15, color: kSapphire)),
            ]),
            const SizedBox(height: 20),
            const _Stages(done: 2),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kBg, borderRadius: BorderRadius.circular(18)),
              child: HStack(gap: 12, [
                const Initials('RK',
                    size: 46,
                    fontSize: 15,
                    fg: Colors.white,
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kAzure, kSapphire])),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Ravi Kumar', size: 15, w: 700),
                    Row(children: [
                      Sv('k533a95', size: 13, color: kStar),
                      SizedBox(width: 4),
                      Flexible(child: T('4.9 · Your delivery partner', size: 13, color: kSub, maxLines: 1, ellipsis: true)),
                    ]),
                  ]),
                ),
                _round('kcb4284', onTap: () => toast(context, 'Chat opens when Ravi is nearby')),
                _round('k011c5f', filled: true, onTap: () => toast(context, 'Calling Ravi…')),
              ]),
            ),
            const SizedBox(height: 20),
            const Row(children: [
              Sv('kc693f3', size: 15, color: kBody),
              SizedBox(width: 10),
              Expanded(
                  child: Rt([R('Share code '), R('4 8 2 1', w: 800, color: kInk), R(' with Ravi at delivery')], size: 13, color: kBody)),
            ]),
            const Spacer(),
            Tap(
              onTap: () => replace(context, 'RxDelivered'),
              child: const T('Live location updates every few seconds', size: 13, w: 700, color: kSub, align: TextAlign.center),
            ),
          ]);
        },
      );
}

class _Stages extends StatelessWidget {
  const _Stages({required this.done});
  final int done; // stages fully done; the next one is active

  @override
  Widget build(BuildContext context) {
    const names = ['Placed', 'Packing', 'On the way', 'Delivered'];
    const icons = ['kfe3382', 'k34422d', 'k99e6c9', 'kf87daa'];
    return LayoutBuilder(builder: (context, c) {
      final seg = (c.maxWidth - 72) / 3;
      return SizedBox(
        height: 72,
        child: Stack(children: [
          Positioned(
              left: 36,
              right: 36,
              top: 21,
              child: Container(height: 3, decoration: BoxDecoration(color: kBorder, borderRadius: BorderRadius.circular(2)))),
          Positioned(
              left: 36,
              top: 21,
              width: seg * done,
              child: Container(height: 3, decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(2)))),
          if (done < 3)
            Positioned(
                left: 36 + seg * done, top: 21, width: seg, child: const Shimmer(height: 3, radius: 2, base: kAzure00, peak: kAzure)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < 4; i++)
              SizedBox(
                width: 72,
                child: Column(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < done ? kGreen : (i == done ? null : kBg),
                      gradient: i == done
                          ? const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kAzure, kSapphire])
                          : null,
                      boxShadow: i == done ? activeShadow : const [],
                    ),
                    child: Center(child: Sv(i < done ? 'kfe3382' : icons[i], size: 19, color: i <= done ? Colors.white : kFaint)),
                  ),
                  const SizedBox(height: 8),
                  T(i == 1 && done > 1 ? 'Packed' : names[i], size: 12, w: 700, color: i <= done ? kInk : kMuted),
                ]),
              ),
          ]),
        ]),
      );
    });
  }
}
