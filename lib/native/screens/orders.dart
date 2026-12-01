import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/orders.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'states.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ordersProvider);
    final loading = async.isLoading && !async.hasValue && !motionOff;
    final v = async.valueOrNull ?? sampleOrders;
    final active = v.active;
    Future<void> refresh() async {
      ref.invalidate(ordersProvider);
      await ref.read(ordersProvider.future);
    }

    if (loading) {
      return NScreen(
        extraBottom: 96,
        slivers: [
          box(const T('Orders', size: 28, w: 800, ls: -0.025), t: 22),
          box(const Skeleton(width: 120, height: 12), t: 24),
          box(const Skeleton(height: 190, radius: 22), t: 12),
          box(const Skeleton(width: 140, height: 12), t: 28),
          for (var i = 0; i < 3; i++) box(const SkeletonCard(lines: 3), t: 12),
        ],
      );
    }
    if (active == null && v.past.isEmpty) {
      return NScreen(
        extraBottom: 96,
        onRefresh: refresh,
        slivers: [
          box(const T('Orders', size: 28, w: 800, ls: -0.025), t: 22),
          box(Padding(padding: const EdgeInsets.only(top: 40), child: ordersEmptyBody(context))),
        ],
      );
    }
    return NScreen(
      extraBottom: 96,
      onRefresh: refresh,
      slivers: [
        box(
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Orders', size: 28, w: 800, ls: -0.025),
                SizedBox(height: 2),
                T('Medicines for your whole family', size: 14, color: kSub),
              ]),
            ),
            Tap(
              scale: 0.92,
              onTap: () => go(context, 'Search'),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [sh(0, 6, 16, kInk08)]),
                child: const Center(child: Sv('k3faba0', size: 20, color: kInk)),
              ),
            ),
          ]),
          t: 22,
        ),
        if (active != null) ...[
          box(Label('ACTIVE · 1'), t: 20),
          box(FadeIn(child: _activeCard(context, active)), t: 12),
        ],
        box(FadeIn(delay: const Duration(milliseconds: 60), child: _refillDue(context)), t: 12),
        box(
          Label('PAST ORDERS · ${v.past.length}', trailing: const T('Last 3 months', size: 13, color: kSub), padding: EdgeInsets.zero),
          t: 24,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          sliver: SliverList.separated(
            itemCount: v.past.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) => FadeIn(delay: Duration(milliseconds: 80 + 40 * i), child: _pastCard(context, v.past[i])),
          ),
        ),
      ],
    );
  }

  Widget _activeCard(BuildContext context, OrderRow o) {
    final onTheWay = o.status == 'out_for_delivery';
    Widget seg(Color c) =>
        Expanded(child: Container(height: 5, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))));
    return Tap(
      scale: 0.98,
      onTap: () => go(context, 'RxTrack'),
      child: Layered(
        padding: const EdgeInsets.all(18),
        base: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [kNavyMid, kNavy]),
          boxShadow: [sh(0, 14, 30, kInk25)],
        ),
        overlay: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const RadialGradient(center: Alignment(0.8, -1), radius: 0.9, colors: [kGlow60, kGlow00]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: kWhite12, borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Sv('k7751a7', size: 14, color: Colors.white),
                const SizedBox(width: 6),
                T(onTheWay ? 'ON THE WAY' : 'PACKING', size: 12, w: 800, ls: 0.06, color: Colors.white),
              ]),
            ),
            const Spacer(),
            T('#${o.id}', size: 13, color: kOnDark),
          ]),
          const SizedBox(height: 14),
          const T('Arriving by', size: 13, color: kOnDark),
          const Rt([R('7:30'), R(' PM', size: 18)], size: 30, w: 800, ls: -0.02, lh: 1.1, color: Colors.white),
          const SizedBox(height: 4),
          T('${o.who} · ${o.line}', size: 14, color: kMist),
          const SizedBox(height: 14),
          HStack(gap: 6, [
            seg(kGreen),
            seg(kGreen),
            const Expanded(child: Shimmer(height: 5)),
            seg(kBorder),
          ]),
          const SizedBox(height: 14),
          const Row(children: [
            Expanded(child: T('Track order', size: 14, w: 700, color: Colors.white)),
            Sv('k2f45b7', size: 18, color: Colors.white),
          ]),
        ]),
      ),
    );
  }

  Widget _refillDue(BuildContext context) => Tap(
        scale: 0.98,
        onTap: () => go(context, 'Refill'),
        child: Card2(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: HStack(gap: 12, [
            IconTile('kaac9a5', size: 44, iconSize: 20, tone: Tone.amber, radius: 14),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('Refill due for Maa', size: 15, w: 700),
                T('Shelcal 500 runs out in 4 days', size: 13, color: kSub),
              ]),
            ),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(999)),
              alignment: Alignment.center,
              child: const T('Refill', size: 13, w: 700, color: Colors.white),
            ),
          ]),
        ),
      );

  Widget _pastCard(BuildContext context, OrderRow o) => Peek(
        actions: [
          PeekAction('View details', CupertinoIcons.doc_text, () => go(context, 'OrderDetail')),
          PeekAction('Reorder', CupertinoIcons.arrow_2_circlepath, () => go(context, 'Refill')),
          PeekAction('Invoice', CupertinoIcons.doc_plaintext, () => go(context, 'Invoice')),
          PeekAction('Share', CupertinoIcons.share, () => shareText(context, 'SarvaMed order #${o.id} · ${o.line} · ${o.total}')),
        ],
        child: Tap(
          scale: 0.99,
          onTap: () => go(context, 'OrderDetail'),
          child: Card2(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HStack(gap: 12, [
                personAvatar(o.whoName, size: 40, fontSize: 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(o.who, size: 15, w: 700),
                    T('#${o.id} · ${o.when}', size: 13, color: kSub),
                  ]),
                ),
                T(o.total, size: 15, w: 800),
              ]),
              const SizedBox(height: 10),
              T(o.line, size: 14, color: kInk2, ellipsis: true),
              const SizedBox(height: 12),
              HStack(gap: 10, [
                Expanded(
                  child: Tap(
                    scale: 0.96,
                    onTap: () => go(context, 'OrderDetail'),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kChipLine)),
                      alignment: Alignment.center,
                      child: const T('Details', size: 14, w: 700, color: kSapphire),
                    ),
                  ),
                ),
                Expanded(
                  child: Tap(
                    scale: 0.96,
                    onTap: () => go(context, 'Refill'),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: kBlueTint),
                      child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Sv('k34c96e', size: 15, color: kSapphire),
                        SizedBox(width: 6),
                        T('Reorder', size: 14, w: 700, color: kSapphire),
                      ]),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      );
}
