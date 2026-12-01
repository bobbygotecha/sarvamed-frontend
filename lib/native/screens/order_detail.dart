import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../kit/kit.dart';
import '../nav.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _busy = false;

  Future<void> _reorder() async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final api = ref.read(apiClientProvider);
      await api.send('DELETE', '/cart');
      await api.send('PUT', '/cart/items/4', body: {'qty': 2});
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    go(context, 'RxPaying');
  }

  @override
  Widget build(BuildContext context) {
    final card = [sh(0, 6, 18, const Color(0x0F10243E))];
    Widget stage(String name, String time) => SizedBox(
          width: 72,
          child: Column(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1E6B45),
                boxShadow: [sh(0, 0, 0, Colors.white, spread: 4)],
              ),
              child: const Center(child: Sv('k4bdee8', size: 14, color: Colors.white)),
            ),
            const SizedBox(height: 6),
            T(name, size: 12, w: 700),
            T(time, size: 11, color: kSub),
          ]),
        );
    Widget item(String name, String sub, String price) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
          child: HStack(gap: 12, [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
              child: const Center(child: Sv('k10f0a7', size: 24)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(name, size: 15, w: 700),
                T(sub, size: 13, color: kSub),
              ]),
            ),
            T(price, size: 15, w: 700),
          ]),
        );
    Widget line(String a, Widget b) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [T(a, size: 14, color: const Color(0xFF2A3A52)), b]);
    return NScreen(
      headerHeight: 84,
      header: TopBar(title: 'Order details', titleSize: 19, sub: '#SM-471120 · 18 Nov 2026', actions: [IconSquare('k68cde8', onTap: () => go(context, 'Help'))]),
      bottom: SheetBar(
        child: Tap(
          scale: 0.98,
          onTap: _busy ? null : _reorder,
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF24508C), kSapphire]),
              boxShadow: [sh(0, 14, 28, const Color(0x47193A65))],
            ),
            child: Row(children: [
              const Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T('₹312', size: 16, w: 700, color: Colors.white, lh: 1.15),
                  T('Same prescription, still valid', size: 12, w: 600, color: Color(0xFFC9D6EA), lh: 1.15),
                ]),
              ),
              if (_busy)
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              else
                const Sv('kdc769f', size: 17, color: Colors.white),
              const SizedBox(width: 6),
              const T('Reorder', size: 16, w: 700, color: Colors.white),
            ]),
          ),
        ),
      ),
      slivers: [
        box(
          VStack(gap: 16, [
            Card2(
              padding: const EdgeInsets.all(18),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: const Color(0xFFE3F1EA), borderRadius: BorderRadius.circular(14)),
                    child: const Center(child: Sv('k8acf4c', size: 22, color: Color(0xFF1E6B45))),
                  ),
                  const SizedBox(width: 12),
                  const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('Delivered', size: 17, w: 800),
                    T('18 Nov, 11:42 AM · in 2 h 28 min', size: 13, color: kSub),
                  ]),
                ]),
                const SizedBox(height: 18),
                Stack(children: [
                  Positioned(left: 36, right: 36, top: 13, child: Container(height: 3, decoration: BoxDecoration(color: const Color(0xFF1E6B45), borderRadius: BorderRadius.circular(2)))),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    stage('Placed', '9:14 AM'),
                    stage('Verified', '9:23 AM'),
                    stage('Packed', '9:48 AM'),
                    stage('Delivered', '11:42 AM'),
                  ]),
                ]),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shadow: card,
              child: HStack(gap: 12, [
                personAvatar('Sunita Sharma'),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('For Maa', size: 15, w: 700),
                    T('Prescribed by Dr. Kavita Iyer', size: 13, color: kSub),
                  ]),
                ),
                LinkButton('View Rx', size: 14, color: kInk, onTap: () => go(context, 'RxViewer')),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(top: 14, bottom: 10), child: T('2 items', size: 16, w: 800)),
                item('Shelcal 500', 'Strip of 15 tablets × 2', '₹240'),
                item('Uprise D3 60K', 'Strip of 4 capsules × 1', '₹72'),
              ]),
            ),
            Card2(
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('Payment', size: 16, w: 800),
                const SizedBox(height: 12),
                line('Item total', const T('₹312', size: 14, color: Color(0xFF2A3A52))),
                const SizedBox(height: 9),
                line('Delivery', const T('FREE', size: 14, w: 700, color: Color(0xFF1E6B45))),
                const SizedBox(height: 9),
                Container(height: 1, color: kLine),
                const SizedBox(height: 9),
                const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [T('Paid', size: 16, w: 800), T('₹312', size: 16, w: 800)]),
                const SizedBox(height: 9),
                const Row(children: [Sv('k931f87', size: 13, color: kSub), SizedBox(width: 6), T('Paid via Google Pay', size: 12, color: kSub)]),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(vertical: 4),
              shadow: card,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(12)),
                      child: const Center(child: Sv('kaa5704', size: 19, color: kSapphire)),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T('Delivered to Home', size: 15, w: 700),
                        T('Flat 302, 5th Block, Koramangala, Bengaluru 560034', size: 13, lh: 1.45, color: kSub),
                      ]),
                    ),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2C5A97), kSapphire])),
                      child: const Center(child: Sv('k1ba9cb', size: 18, color: Colors.white)),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T('Ravi Kumar', size: 15, w: 700),
                        T('Your delivery partner', size: 13, color: kSub),
                      ]),
                    ),
                    const Pill('5.0', bg: Color(0xFFFFF6DF), fg: Color(0xFF7A5A00), size: 13, w: 800, h: 30, icon: Sv('k5f2444', size: 14, color: Color(0xFFE0A43A))),
                  ]),
                ),
              ]),
            ),
            Row(children: [
              Expanded(child: SecondaryButton('Invoice', icon: const Sv('k0c8266', size: 17, color: kSapphire), onTap: () => go(context, 'Invoice'))),
              const SizedBox(width: 10),
              Expanded(child: SecondaryButton('Get help', icon: const Sv('k1d90f3', size: 17, color: kSapphire), onTap: () => go(context, 'Help'))),
            ]),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
