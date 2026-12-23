import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/live_config.dart';
import '../../core/providers.dart';
import '../data/order.dart';
import '../data/orders.dart';
import '../data/session.dart';
import '../kit/glass_header.dart';
import '../kit/actions.dart';
import '../kit/kit.dart';
import '../kit/safety.dart';
import '../kit/scenes.dart';
import '../kit/search_header.dart';
import '../nav.dart';
import 'states.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key, this.search = false});

  /// Opened from the footer's search bar: a search field over every order.
  final bool search;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {

  /// Who the orders were for ("Papa"); null for everyone.
  String? _for;

  /// "In progress", "Delivered" or "Cancelled"; null for all.
  String? _stage;

  final _qc = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _qc.dispose();
    super.dispose();
  }

  /// Matches a medicine, the order number, who it was for, or the status.
  bool _matches(OrderRow o) {
    final q = _q.toLowerCase();
    return q.isEmpty || '${o.line} ${o.id} ${o.who} ${o.whoName} ${orderStage(o.status)} ${o.when}'.toLowerCase().contains(q);
  }

  Widget _searchPage(List<OrderRow> everything, bool loading) {
    final hits = [for (final o in everything) if (_matches(o)) o];
    return NScreen(
      bottom: SearchHeader(controller: _qc, hint: 'Search orders', onChanged: (v) => setState(() => _q = v.trim())),
      slivers: [
          box(const T('Orders', size: 28, w: 800, ls: -0.025), t: 22),
        if (_q.isEmpty)
          box(const T('Search by medicine, order number or family member', size: 14, color: kSub), t: 14)
        else ...[
          if (!loading && hits.isNotEmpty)
            box(T('${hits.length} ${hits.length == 1 ? 'order' : 'orders'}', size: 13, w: 700, color: kSub), t: 10),
          if (!loading && hits.isEmpty) box(const SwaraEmpty('No orders match', body: 'Try a medicine name or order number.'), t: 18),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            sliver: SliverList.separated(
              itemCount: hits.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _pastCard(context, hits[i]),
            ),
          ),
        ],
      ],
    );
  }

  bool _keep(OrderRow o) => (_for == null || orderFor(o) == _for) && (_stage == null || orderStage(o.status) == _stage);

  /// The filter sheet: who the orders were for, and their status.
  Future<void> _openFilters(List<OrderRow> all) async {
    final people = <String>[for (final o in all) orderFor(o)].toSet().toList();
    var who = _for;
    var stage = _stage;
    Widget section(String title, List<String> options, String? value, ValueChanged<String?> pick, StateSetter set) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(left: 4, bottom: 10), child: Label(title, size: 11, ls: 0.12, color: kSub)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final o in options)
              Choice(o, selected: (value ?? options.first) == o, onTap: () => set(() => pick(o == options.first ? null : o))),
          ]),
        ]);
    final ok = await showAppSheet<bool>(
      context,
      title: 'Filter orders',
      builder: (c, sc) => StatefulBuilder(
        builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(kPad, 4, kPad, 20), children: [
              section('ORDERS FOR', ['Everyone', ...people], who, (v) => who = v, set),
              const SizedBox(height: 24),
              section('STATUS', const ['All orders', 'In progress', 'Delivered', 'Cancelled'], stage, (v) => stage = v, set),
            ]),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(kPad, 8, kPad, 16 + MediaQuery.paddingOf(c).bottom),
            child: Row(children: [
              Expanded(
                child: SecondaryButton('Clear', onTap: () {
                  set(() {
                    who = null;
                    stage = null;
                  });
                }),
              ),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: PrimaryButton('Show orders', onTap: () => Navigator.of(c).pop(true))),
            ]),
          ),
        ]),
      ),
    );
    if (ok == true && mounted) {
      setState(() {
        _for = who;
        _stage = stage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ordersProvider);
    final loading = async.isLoading && !async.hasValue && !motionOff;
    final all = async.valueOrNull ?? (ref.watch(sampleModeProvider) ? sampleOrders : const OrdersView(active: null, past: []));
    final everything = [...all.actives, ...all.past];
    final shownActive = all.actives.where(_keep).toList();
    final v = OrdersView(active: shownActive.firstOrNull, more: shownActive.skip(1).toList(), past: all.past.where(_keep).toList());
    final filtered = _for != null || _stage != null;
    final active = v.active;
    ref.watch(liveConfigProvider);
    if (widget.search) return _searchPage(everything, loading);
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
    if (all.active == null && all.past.isEmpty) {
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
            if (glassHeaderHere(context))
              GlassHeaderItems.at(HeaderButton(
                  id: 'filter',
                  symbol: 'line.3.horizontal.decrease',
                  label: tr('Filter orders'),
                  badge: filtered,
                  onTap: () => _openFilters(everything)))
            else
            Tap(
              scale: 0.92,
              label: 'Filter orders',
              onTap: () => _openFilters(everything),
              child: Stack(clipBehavior: Clip.none, children: [
                LiquidGlass(
                  width: 44,
                  height: 44,
                  shape: BoxShape.circle,
                  tint: filtered ? const Color(0xF0234A80) : null,
                  child: Icon(CupertinoIcons.slider_horizontal_3, size: 20, color: filtered ? Colors.white : kInk),
                ),
                if (filtered)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(color: kOrange, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: Center(child: T('${(_for != null ? 1 : 0) + (_stage != null ? 1 : 0)}', size: 9, w: 800, color: Colors.white)),
                    ),
                  ),
              ]),
            ),
          ]),
          t: 22,
        ),
        if (filtered)
          box(
            Row(children: [
              Expanded(
                child: T('Showing ${[if (_stage != null) _stage!.toLowerCase() else 'all', 'orders', if (_for != null) 'for $_for'].join(' ')}',
                    size: 14, w: 600, color: kInk2, ellipsis: true),
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 32),
                onPressed: () => setState(() {
                  _for = null;
                  _stage = null;
                }),
                child: const T('Clear', size: 14, w: 700, color: kSapphire),
              ),
            ]),
            t: 12,
          ),
        if (active == null && v.past.isEmpty)
          box(
            const SwaraEmpty('No orders match', body: 'Try another person or status.'),
            t: 8,
          ),
        if (active != null) ...[
          box(Label('ACTIVE · ${v.actives.length}'), t: 20),
          for (final (i, o) in v.actives.indexed)
            box(FadeIn(delay: Duration(milliseconds: 40 * i), child: _activeCard(context, o)), t: 12),
        ],
        if (!filtered && ref.watch(sampleModeProvider) && ref.watch(liveConfigProvider).on(Feature.refills)) box(FadeIn(delay: const Duration(milliseconds: 60), child: _refillDue(context)), t: 12),
        if (v.past.isNotEmpty)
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

  /// Opens an order where it stands: waiting for review, a price to
  /// approve, on its way, or its details.
  void _open(BuildContext context, OrderRow o) {
    if (ref.read(sampleModeProvider)) {
      go(context, 'RxTrack');
      return;
    }
    lastOrderId = o.id;
    go(
        context,
        switch (o.status) {
          'uploaded' || 'verified' => 'RxVerify',
          'quoted' => 'RxQuote',
          'paid' || 'packed' || 'out_for_delivery' => 'RxTrack',
          'approved' => 'RxTrack',
          _ => 'OrderDetail',
        });
  }

  void _details(BuildContext context, OrderRow o) {
    if (!ref.read(sampleModeProvider)) lastOrderId = o.id;
    go(context, 'OrderDetail');
  }

  Future<void> _reorder(BuildContext context, OrderRow o) async {
    if (ref.read(sampleModeProvider)) {
      go(context, 'Refill');
      return;
    }
    if (await reorder(context, ref, o.id) && context.mounted) go(context, 'RxCart');
  }

  void _invoice(BuildContext context, OrderRow o) =>
      ref.read(sampleModeProvider) ? go(context, 'Invoice') : openInvoice(context, ref, o.id);

  Widget _activeCard(BuildContext context, OrderRow o) {
    final onTheWay = o.status == 'out_for_delivery';
    final live = !ref.watch(sampleModeProvider);
    Widget seg(Color c) =>
        Expanded(child: Container(height: 5, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))));
    return Tap(
      scale: 0.98,
      onTap: () => _open(context, o),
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
          // the status keeps its width; only the order number gives way
          Row(children: [
            Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: kWhite12, borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Sv('k7751a7', size: 14, color: Colors.white),
                const SizedBox(width: 6),
                T(live ? orderStatusText(o.status).toUpperCase() : (onTheWay ? 'ON THE WAY' : 'PACKING'),
                    size: 12, w: 800, ls: 0.06, color: Colors.white, maxLines: 1),
              ]),
            ),
            const SizedBox(width: 8),
            const VerifiedBadge(dark: true, label: 'Verified'),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: T('#${orderShortId(o.id)}', size: 13, color: kOnDark, maxLines: 1, ellipsis: true),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          if (live)
            T(orderStatusText(o.status), size: 24, w: 800, ls: -0.02, lh: 1.15, color: Colors.white)
          else ...[
            const T('Arriving by', size: 13, color: kOnDark),
            const Rt([R('7:30'), R(' PM', size: 18)], size: 30, w: 800, ls: -0.02, lh: 1.1, color: Colors.white),
          ],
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
          Row(children: [
            Expanded(
                child: T(
                    live
                        ? switch (o.status) {
                            'quoted' => 'See the price and approve',
                            'uploaded' || 'verified' => 'See progress',
                            _ => 'Track order',
                          }
                        : 'Track order',
                    size: 14,
                    w: 700,
                    color: Colors.white)),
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
          PeekAction('View details', CupertinoIcons.doc_text, () => _details(context, o)),
          if (o.status == 'delivered' && ref.read(liveConfigProvider).on(Feature.reorder)) PeekAction('Reorder', CupertinoIcons.arrow_2_circlepath, () => _reorder(context, o)),
          if (o.status == 'delivered' && ref.read(liveConfigProvider).on(Feature.invoices)) PeekAction('Invoice', CupertinoIcons.doc_plaintext, () => _invoice(context, o)),
          PeekAction('Share', CupertinoIcons.share, () => shareText(context, 'SarvaMed order #${o.id} · ${o.line} · ${o.total}')),
        ],
        child: Tap(
          scale: 0.99,
          onTap: () => _details(context, o),
          child: Card2(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HStack(gap: 12, [
                personAvatar(o.whoName, size: 40, fontSize: 13),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    T(o.who, size: 15, w: 700),
                    T('#${orderShortId(o.id)} · ${o.when}', size: 13, color: kSub),
                  ]),
                ),
                T(o.total, size: 15, w: 800),
              ]),
              const SizedBox(height: 10),
              T(o.line, size: 14, color: kInk2, ellipsis: true),
              if (o.status == 'delivered') ...[
                const SizedBox(height: 8),
                const Row(children: [VerifiedBadge()]),
              ],
              const SizedBox(height: 12),
              HStack(gap: 10, [
                Expanded(
                  child: Tap(
                    scale: 0.96,
                    onTap: () => _details(context, o),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kChipLine)),
                      alignment: Alignment.center,
                      child: const T('Details', size: 14, w: 700, color: kSapphire),
                    ),
                  ),
                ),
                if (ref.read(liveConfigProvider).on(Feature.reorder)) Expanded(
                  child: Tap(
                    scale: 0.96,
                    onTap: () => _reorder(context, o),
                    child: LiquidGlass(height: 42, radius: 12, tint: const Color(0xD9E3ECF8), child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Sv('k34c96e', size: 15, color: kSapphire),
                        SizedBox(width: 6),
                        T('Reorder', size: 14, w: 700, color: kSapphire),
                      ])),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      );
}
