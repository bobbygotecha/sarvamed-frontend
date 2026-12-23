import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/meds.dart';
import '../data/order.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

class _M {
  _M(this.id, this.name, this.sub, this.price, this.qty, {this.on = true, this.warn = false});
  final int id;
  final String name;
  final String sub;
  final int price;
  final int qty;
  bool on;
  final bool warn;
}

class RefillScreen extends ConsumerStatefulWidget {
  const RefillScreen({super.key});

  @override
  ConsumerState<RefillScreen> createState() => _RefillScreenState();
}

class _RefillScreenState extends ConsumerState<RefillScreen> {
  final _meds = [
    _M(1, 'Telmisartan 40 mg', '1 strip · runs out in 3 days', 142, 1, warn: true),
    _M(2, 'Metformin 500 mg', '2 strips · runs out in 9 days', 76, 2),
    _M(3, 'Atorvastatin 10 mg', '1 strip · runs out in 12 days', 96, 1, on: false),
  ];
  bool _auto = false;
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final api = ref.read(apiClientProvider);
      await api.send('DELETE', '/cart');
      for (final m in _meds.where((m) => m.on)) {
        await api.send('PUT', '/cart/items/${m.id}', body: {'qty': m.qty});
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    go(context, 'RxPaying');
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(sampleModeProvider)) return const _RefillLive();
    final sel = _meds.where((m) => m.on).toList();
    final total = sel.fold<int>(0, (a, m) => a + m.price);
    const card = cardShadow;
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Refill for Papa', titleSize: 19, sub: 'From order #SM-482913'),
      bottom: SheetBar(
        child: Tap(
          scale: 0.98,
          onTap: sel.isEmpty || _busy ? null : _go,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: sel.isEmpty ? 0.5 : 1,
            child: LiquidGlass(
              height: 56,
              radius: 999,
              tint: kGlassSapphire,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('₹$total', size: 16, w: 700, lh: 1.15, color: Colors.white),
                    T('${sel.length} ${sel.length == 1 ? 'medicine' : 'medicines'}', size: 12, w: 600, lh: 1.15, color: kOnDark),
                  ]),
                ),
                if (_busy)
                  const SizedBox(width: 18, height: 18, child: CupertinoActivityIndicator(color: Colors.white, radius: 8))
                else
                  const T('Refill now', size: 16, w: 700, color: Colors.white),
                const SizedBox(width: 6),
                const Sv('k296775', size: 18, color: Colors.white),
              ]),
            ),
          ),
        ),
      ),
      slivers: [
        box(
          VStack(gap: 16, [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                    begin: Alignment(-0.6, -1), end: Alignment(0.6, 1), colors: [kAzure, kSapphire, kNavy], stops: [0, 0.6, 1]),
              ),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: kWhite14, border: Border.all(color: kWhite20)),
                  child: const Center(child: Sv('kcc9154', size: 21, color: Colors.white)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T('No new prescription needed', size: 15, w: 800, color: Colors.white),
                    T('Dr. Meera Rao’s prescription is valid until May 2027', size: 13, color: kOnDark),
                  ]),
                ),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(top: 14), child: T('Choose what to refill', size: 16, w: 800)),
                for (var i = 0; i < _meds.length; i++)
                  Tap(
                    scale: 0.99,
                    onTap: () => setState(() => _meds[i].on = !_meds[i].on),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: kLine)) : null),
                      child: Row(children: [
                        NCheck(value: _meds[i].on, size: 24, radius: 8, onChanged: (v) => setState(() => _meds[i].on = v)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            T(_meds[i].name, size: 15, w: 700),
                            T(_meds[i].sub, size: 13, color: _meds[i].warn ? kAmber : kSub),
                          ]),
                        ),
                        T('₹${_meds[i].price}', size: 15, w: 800),
                      ]),
                    ),
                  ),
              ]),
            ),
            NGroup([
              NRow(
                leading: IconTile('k46a690'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                title: 'Refill automatically',
                sub: 'We’ll order 3 days before it runs out',
                trailing: NSwitch(value: _auto, onChanged: (v) => setState(() => _auto = v)),
                onTap: () => setState(() => _auto = !_auto),
              ),
            ]),
            NGroup([
              NRow(
                leading: IconTile('kaa5704'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                title: 'Deliver to Papa’s house',
                sub: 'Jayanagar 4th Block · tomorrow by 11 AM',
                chevron: true,
                onTap: () => go(context, 'Addresses'),
              ),
            ]),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}

/// A preview of the refill reminder as it appears on the lock screen.
class LockNotifScreen extends StatefulWidget {
  const LockNotifScreen({super.key});

  @override
  State<LockNotifScreen> createState() => _LockNotifScreenState();
}

class _LockNotifScreenState extends State<LockNotifScreen> {
  bool _in = motionOff;

  @override
  void initState() {
    super.initState();
    if (!motionOff) {
      Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        setState(() => _in = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return scene(dark: true, bg: kNavyInk, children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: RadialGradient(center: Alignment(0.4, -0.6), radius: 0.9, colors: [kAzure, kAzure00], stops: [0, 0.7])),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: RadialGradient(center: Alignment(-0.8, 0.8), radius: 0.8, colors: [Color(0xFF24508A), kCobalt00], stops: [0, 0.7])),
        ),
      ),
      Positioned(
        top: top + 70 - 47,
        left: 0,
        right: 0,
        child: const Column(children: [
          T('Sunday, 20 December', size: 16, w: 600, color: kOnDark),
          T('9:05', size: 88, w: 300, lh: 1, ls: -0.04, color: Colors.white),
        ]),
      ),
      AnimatedPositioned(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutBack,
        top: top + (_in ? 270 - 47 : 150),
        left: 14,
        right: 14,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: _in ? 1 : 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(color: kWhite78, borderRadius: BorderRadius.circular(26)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(color: kSapphire, borderRadius: BorderRadius.circular(6)),
                      child: const Center(child: T('स', size: 11, w: 800, color: Colors.white, deva: true)),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(child: T('SARVAMED', size: 13, w: 700, ls: 0.02, color: kInk2)),
                    const T('now', size: 13, color: kSub),
                  ]),
                  const SizedBox(height: 8),
                  const T('Papa’s Telmisartan runs out in 3 days', size: 16, w: 800),
                  const SizedBox(height: 2),
                  const T('Reorder with the same prescription. Arrives tomorrow.', size: 14, lh: 1.45, color: kInk2),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: Tap(
                        scale: 0.96,
                        onTap: () => replace(context, 'Refill'),
                        child: LiquidGlass(height: 44, radius: 14, tint: kGlassSapphire, child: const Center(child: T('Refill now', size: 14, w: 700, color: Colors.white))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tap(
                        scale: 0.96,
                        onTap: () {
                          toast(context, 'We’ll remind you tomorrow');
                          back(context);
                        },
                        child: LiquidGlass(height: 44, radius: 14, tint: const Color(0xB3FFFFFF), child: const Center(child: T('Tomorrow', size: 14, w: 700))),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: bottom > 0 ? 8 : 14,
        left: 0,
        right: 0,
        child: Center(
          child: GestureDetector(
            onVerticalDragEnd: (_) => back(context),
            child: Container(width: 134, height: 5, decoration: BoxDecoration(color: kWhite70, borderRadius: BorderRadius.circular(3))),
          ),
        ),
      ),
    ]);
  }
}

/// Refills on the live server: everyone's scheduled medicines, lowest stock
/// first; the ones you tick go into the cart.
class _RefillLive extends ConsumerStatefulWidget {
  const _RefillLive();

  @override
  ConsumerState<_RefillLive> createState() => _RefillLiveState();
}

class _RefillLiveState extends ConsumerState<_RefillLive> {
  Set<int>? _on;
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final api = ref.read(apiClientProvider);
      for (final id in _on!) {
        await api.send('POST', '/medications/$id/refill');
      }
      ref.invalidate(cartProvider);
      if (mounted) go(context, 'RxCart');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final meds = ref.watch(scheduledMedsProvider);
    final list = meds.valueOrNull;
    if (list != null) _on ??= {for (final m in list) if (m.low) m.id};
    final on = _on ?? <int>{};
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Refill medicines', titleSize: 19, sub: 'Pick what to reorder'),
      onRefresh: () async {
        ref.invalidate(scheduledMedsProvider);
        await ref.read(scheduledMedsProvider.future).catchError((_) => const <ScheduledMed>[]);
      },
      bottom: list == null || list.isEmpty
          ? null
          : SheetBar(
              child: PrimaryButton(on.isEmpty ? 'Pick a medicine' : '${tr('Add to cart')} (${on.length})',
                  enabled: on.isNotEmpty, loading: _busy, onTap: _go)),
      slivers: [
        box(
          meds.hasError && list == null
              ? LoadError(meds.error, onRetry: () => ref.invalidate(scheduledMedsProvider))
              : list == null
                  ? const SkeletonCard(lines: 3)
                  : list.isEmpty
                      ? Card2(
                          padding: const EdgeInsets.all(20),
                          child: Column(children: [
                            const T('No medicines on a schedule yet', size: 17, w: 800),
                            const SizedBox(height: 4),
                            const T('Add medicines to someone’s schedule and refills show up here before they run out.',
                                size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
                            const SizedBox(height: 14),
                            PrimaryButton('Search medicines', height: 48, onTap: () => openMedicineSearch(context)),
                          ]),
                        )
                      : NGroup(inset: 60, [
                          for (final m in list)
                            NRow(
                              leading: Icon(on.contains(m.id) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                  size: 26, color: on.contains(m.id) ? kSapphire : kMuted),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              title: m.name,
                              sub: [
                                '${tr('For')} ${m.who}',
                                if (m.left != null) m.left == 1 ? tr('1 left') : '${m.left} ${tr('left')}',
                              ].join(' · '),
                              trailing: m.low ? const Pill('Running low', bg: kAmberTint, fg: kAmber, size: 11, w: 800, padX: 8) : null,
                              onTap: () => setState(() => on.contains(m.id) ? on.remove(m.id) : on.add(m.id)),
                            ),
                        ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
