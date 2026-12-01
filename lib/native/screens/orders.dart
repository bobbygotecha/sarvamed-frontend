import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/orders.dart';
import '../kit/kit.dart';
import '../nav.dart';
import 'states.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(ordersProvider).valueOrNull ?? sampleOrders;
    final active = v.active;
    if (active == null && v.past.isEmpty) {
      return NScreen(
        extraBottom: 96,
        onRefresh: () async {
          ref.invalidate(ordersProvider);
          await ref.read(ordersProvider.future);
        },
        slivers: [
          box(const T('Orders', size: 28, w: 800, ls: -0.025), t: 22),
          box(Padding(padding: const EdgeInsets.only(top: 40), child: ordersEmptyBody(context))),
        ],
      );
    }
    return NScreen(
      extraBottom: 96,
      onRefresh: () async {
        ref.invalidate(ordersProvider);
        await ref.read(ordersProvider.future);
      },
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
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [sh(0, 6, 16, const Color(0x1410243E))]),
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
    Widget seg(Color c) => Expanded(child: Container(height: 5, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))));
    return Tap(
      scale: 0.98,
      onTap: () => go(context, 'RxTrack'),
      child: Layered(
        padding: const EdgeInsets.all(18),
        base: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment(-0.4, -1), end: Alignment(0.4, 1), colors: [Color(0xFF142E52), Color(0xFF10243E)]),
          boxShadow: [sh(0, 14, 30, const Color(0x4010243E))],
        ),
        overlay: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const RadialGradient(center: Alignment(0.8, -1), radius: 0.9, colors: [Color(0x992A5590), Color(0x002A5590)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Sv('k7751a7', size: 14, color: Colors.white),
                const SizedBox(width: 6),
                T(onTheWay ? 'ON THE WAY' : 'PACKING', size: 12, w: 800, ls: 0.06, color: Colors.white),
              ]),
            ),
            const Spacer(),
            T('#${o.id}', size: 13, color: const Color(0xFFC9D6EA)),
          ]),
          const SizedBox(height: 14),
          const T('Arriving by', size: 13, color: Color(0xFFC9D6EA)),
          const Rt([R('7:30'), R(' PM', size: 18)], size: 30, w: 800, ls: -0.02, lh: 1.1, color: Colors.white),
          const SizedBox(height: 4),
          T('${o.who} · ${o.line}', size: 14, color: const Color(0xFFE7EBF2)),
          const SizedBox(height: 14),
          HStack(gap: 6, [
            seg(const Color(0xFF1E6B45)),
            seg(const Color(0xFF1E6B45)),
            const Expanded(child: Shimmer(height: 5)),
            seg(const Color(0xFFE1E7F0)),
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
          shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
          child: HStack(gap: 12, [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: const Color(0xFFFDF1E4), borderRadius: BorderRadius.circular(14)),
              child: const Center(child: Sv('kaac9a5', size: 20, color: Color(0xFF995800))),
            ),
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

  Widget _pastCard(BuildContext context, OrderRow o) => Tap(
        scale: 0.99,
        onTap: () => go(context, 'OrderDetail'),
        child: Card2(
          shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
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
            T(o.line, size: 14, color: const Color(0xFF33445C), ellipsis: true),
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
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0xFFEEF3FA)),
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
      );
}
