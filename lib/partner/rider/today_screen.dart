import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../native/kit/kit.dart';
import 'rider_api.dart';
import 'rider_providers.dart';
import 'rider_ui.dart';

/// Today's totals and every past delivery, newest first.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  static const _pageSize = 20;
  final List<RiderPast> _rows = [];
  int _page = 0;
  bool _more = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  Future<void> _next() async {
    if (_loading || !_more) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(riderApiProvider).history(page: _page + 1, pageSize: _pageSize);
      if (!mounted) return;
      setState(() {
        _page++;
        _rows.addAll(rows);
        _more = rows.length == _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(riderTodayProvider);
    setState(() {
      _rows.clear();
      _page = 0;
      _more = true;
    });
    await _next();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(riderTodayProvider);
    return RiderTextScale(
        child: NScreen(
      onRefresh: _refresh,
      header: riderTopBar(title: 'Today and history'),
      headerHeight: 60,
      slivers: [
        ...asyncSlivers<RiderToday>(today, onRetry: () => ref.invalidate(riderTodayProvider), skeletons: 1, top: 8, data: (t) => [box(_Totals(t), t: 8)]),
        box(const Label('Past deliveries'), t: 24, b: 10),
        if (_rows.isEmpty && !_loading && _error == null)
          box(const Card2(child: T('No deliveries yet. They show here once delivered.', size: 15, color: kSub, align: TextAlign.center)))
        else if (_rows.isNotEmpty)
          box(NGroup([for (final r in _rows) _PastRow(r)], inset: 16)),
        if (_error != null) box(LoadError(_error, onRetry: _next), t: 12),
        if (_loading) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator.adaptive()))),
        if (_more && !_loading && _error == null && _rows.isNotEmpty) box(Center(child: RiderLink('Show more', onTap: _next)), t: 8),
      ],
    ));
  }
}

class _Totals extends StatelessWidget {
  const _Totals(this.t);
  final RiderToday t;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card2(
          child: Row(children: [
            Expanded(child: StatBox(value: '${t.deliveriesDone}', label: 'Delivered today')),
            Expanded(child: StatBox(value: rupees(t.cashCollected), label: 'Cash collected today')),
          ]),
        ),
        const SizedBox(height: 12),
        Card2(
          color: t.cashToHandOverOrders > 0 ? kAmberTint : Colors.white,
          child: Row(children: [
            Icon(Icons.account_balance_wallet_rounded, size: 28, color: t.cashToHandOverOrders > 0 ? kAmber : kSub),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const T('Cash to hand over', size: 14, w: 700, color: kSub),
                T(rupees(t.cashToHandOver), size: 26, w: 800, color: t.cashToHandOverOrders > 0 ? kAmber : kInk),
                if (t.cashToHandOverOrders > 0)
                  T(t.cashToHandOverOrders == 1 ? 'From 1 delivery' : 'From ${t.cashToHandOverOrders} deliveries', size: 13, color: kSub),
              ]),
            ),
          ]),
        ),
      ]);
}

class _PastRow extends StatelessWidget {
  const _PastRow(this.r);
  final RiderPast r;

  @override
  Widget build(BuildContext context) {
    final at = r.deliveredAt;
    final when = at == null ? '' : DateFormat('d MMM, h:mm a').format(at);
    final place = [r.area, r.pincode].where((s) => s.isNotEmpty).join(' · ');
    final diff = (double.tryParse(r.cashCollected) ?? 0) - (double.tryParse(r.cashDue) ?? 0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(place.isEmpty ? r.shortId : place, size: 15, w: 700),
            T([when, if (r.storeName.isNotEmpty) r.storeName].where((s) => s.isNotEmpty).join(' · '), size: 13, color: kSub),
            if (r.cash && r.cashMismatch)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: RiderTag(diff < 0 ? 'Short by ${rupees('${-diff}')}' : 'Extra ${rupees('$diff')}', bg: kRedTint, fg: kRed),
              ),
          ]),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          T(r.cash ? rupees(r.cashCollected) : 'Online', size: 15, w: 800, color: r.cash ? kInk : kSub),
          if (r.cash) T(r.handedOver ? 'Handed over' : 'With you', size: 12, w: 700, color: r.handedOver ? kGreen : kAmber),
        ]),
      ]),
    );
  }
}
