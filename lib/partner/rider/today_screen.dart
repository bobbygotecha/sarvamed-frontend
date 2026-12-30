import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_providers.dart';
import 'rider_api.dart';
import 'rider_providers.dart';
import 'rider_ui.dart';

/// The rider's Today tab in the SarvaMed Partner app: today's totals, the
/// cash to hand over, and today's deliveries; "All past deliveries" opens the
/// whole history. A page body like [RiderHome]: the Partner shell gives it the
/// title, the glass header and the footer tabs.
class RiderToday extends ConsumerWidget {
  const RiderToday({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A delivery finished somewhere: the totals and the list change.
    ref.listen(partnerEventsProvider, (_, next) {
      if (next.hasValue) _refresh(ref);
    });
    final today = ref.watch(riderTodayProvider);
    final recent = ref.watch(riderRecentProvider);
    final now = ref.watch(clockProvider)();
    final todays = [for (final r in recent.valueOrNull ?? const <RiderPast>[]) if (_sameDay(r.deliveredAt, now)) r];
    return RiderTextScale(
      child: NScreen(
        // Clear of the shell's glass footer, as the customer's tab pages are.
        extraBottom: 96,
        onRefresh: () async {
          _refresh(ref);
          await ref.read(riderTodayProvider.future).catchError((_) => const RiderTotals());
        },
        slivers: [
          ...asyncSlivers<RiderTotals>(
            today,
            onRetry: () => ref.invalidate(riderTodayProvider),
            skeletons: 1,
            top: 8,
            data: (t) => [box(_Totals(t), t: 8)],
          ),
          box(
            Label('DELIVERED TODAY', trailing: todays.isEmpty ? null : T('${todays.length}', size: 13, w: 800, color: kSub)),
            t: 24,
          ),
          ...asyncSlivers<List<RiderPast>>(
            recent,
            onRetry: () => ref.invalidate(riderRecentProvider),
            skeletons: 2,
            top: 12,
            data: (_) => [
              box(
                todays.isEmpty
                    ? const RiderEmpty(
                        icon: Icons.inventory_2_rounded,
                        title: 'Nothing delivered yet today',
                        body: 'Deliveries show here once the customer has their bag.',
                      )
                    : NGroup([for (final r in todays) PastRow(r)], inset: 72),
                t: 12,
              ),
            ],
          ),
          box(
            NGroup([
              NRow(
                leading: const RiderTile(Icons.history_rounded, size: 40, radius: 12),
                title: 'All past deliveries',
                sub: 'Cash and handovers, day by day',
                chevron: true,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => const RiderHistoryScreen())),
              ),
            ]),
            t: 16,
          ),
        ],
      ),
    );
  }

  static void _refresh(WidgetRef ref) {
    ref.invalidate(riderTodayProvider);
    ref.invalidate(riderRecentProvider);
  }
}

bool _sameDay(DateTime? a, DateTime b) => a != null && a.year == b.year && a.month == b.month && a.day == b.day;

/// "TODAY", "YESTERDAY" or "21 Dec".
String _dayTitle(DateTime day, DateTime now) {
  if (_sameDay(day, now)) return 'TODAY';
  if (_sameDay(day, now.subtract(const Duration(days: 1)))) return 'YESTERDAY';
  return DateFormat('d MMM').format(day);
}

/// Every past delivery, newest first, grouped by day (a pushed page, like
/// the customer's order pages).
class RiderHistoryScreen extends ConsumerStatefulWidget {
  const RiderHistoryScreen({super.key});

  @override
  ConsumerState<RiderHistoryScreen> createState() => _RiderHistoryScreenState();
}

class _RiderHistoryScreenState extends ConsumerState<RiderHistoryScreen> {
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
    setState(() {
      _rows.clear();
      _page = 0;
      _more = true;
    });
    await _next();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    // Rows come newest first: a new group starts where the day changes.
    final groups = <(String, List<RiderPast>)>[];
    for (final r in _rows) {
      final at = r.deliveredAt;
      final title = at == null ? 'EARLIER' : _dayTitle(at, now);
      if (groups.isEmpty || groups.last.$1 != title) groups.add((title, []));
      groups.last.$2.add(r);
    }
    return RiderTextScale(
      child: NScreen(
        onRefresh: _refresh,
        headerHeight: 84,
        header: riderTopBar(title: 'Past deliveries', sub: 'Newest first'),
        slivers: [
          if (_rows.isEmpty && !_loading && _error == null)
            box(
              const RiderEmpty(
                icon: Icons.inventory_2_rounded,
                title: 'No deliveries yet',
                body: 'They show here once delivered.',
              ),
              t: 4,
            ),
          for (final (i, g) in groups.indexed) ...[
            box(_DayLabel(g.$1, g.$2), t: i == 0 ? 4 : 24),
            box(NGroup([for (final r in g.$2) PastRow(r)], inset: 72), t: 10),
          ],
          if (_error != null) box(LoadError(_error, onRetry: _next), t: 12),
          if (_loading && _rows.isEmpty) ...[
            box(const SkeletonCard(), t: 4),
            box(const SkeletonCard(), t: 12),
          ] else if (_loading)
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(20), child: Center(child: CupertinoActivityIndicator()))),
          if (_more && !_loading && _error == null && _rows.isNotEmpty) box(Center(child: RiderLink('Show more', onTap: _next)), t: 8),
        ],
      ),
    );
  }
}

/// A day's label with its cash total on the right.
class _DayLabel extends StatelessWidget {
  const _DayLabel(this.title, this.rows);
  final String title;
  final List<RiderPast> rows;

  @override
  Widget build(BuildContext context) {
    final cash = rows.where((r) => r.cash).fold<double>(0, (s, r) => s + (double.tryParse(r.cashCollected) ?? 0));
    return Label(
      title,
      trailing: T(
        cash > 0 ? '${rows.length} · ${rupees(cash.toStringAsFixed(2))}' : '${rows.length}',
        size: 13,
        w: 800,
        color: kSub,
      ),
    );
  }
}

/// Today's totals, as the customer's summary cards: the counts on one white
/// card, the cash to hand over on its own (amber while there is some).
class _Totals extends StatelessWidget {
  const _Totals(this.t);
  final RiderTotals t;

  @override
  Widget build(BuildContext context) {
    final owe = t.cashToHandOverOrders > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card2(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: StatBox(value: '${t.deliveriesDone}', label: 'Delivered today')),
            Container(width: 1, color: kLine, margin: const EdgeInsets.symmetric(horizontal: 14)),
            Expanded(child: StatBox(value: rupees(t.cashCollected), label: 'Cash collected today')),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card2(
        color: owe ? kAmberTint : Colors.white,
        shadow: owe ? const [] : cardShadow,
        child: Row(children: [
          RiderTile(Icons.account_balance_wallet_rounded, tone: owe ? Tone.white : Tone.neutral, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T('Cash to hand over', size: 14, w: 700, color: owe ? kAmber : kSub),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: T(rupees(t.cashToHandOver), size: 26, w: 800, ls: -0.02, color: owe ? kAmber : kInk),
              ),
              if (owe) T(t.cashToHandOverOrders == 1 ? 'From 1 delivery' : 'From ${t.cashToHandOverOrders} deliveries', size: 13, color: kInk2),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

/// One past delivery as a grouped-list row: where it went, when and from
/// which store; the cash (or Online) and whether it was handed over.
class PastRow extends StatelessWidget {
  const PastRow(this.r, {super.key});
  final RiderPast r;

  @override
  Widget build(BuildContext context) {
    final at = r.deliveredAt;
    final when = at == null ? '' : DateFormat('h:mm a').format(at);
    final place = [r.area, r.pincode].where((s) => s.isNotEmpty).join(' · ');
    final diff = (double.tryParse(r.cashCollected) ?? 0) - (double.tryParse(r.cashDue) ?? 0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RiderTile(r.cash ? Icons.payments_rounded : Icons.verified_rounded, tone: r.cash ? Tone.amber : Tone.green, size: 44),
        const SizedBox(width: 12),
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
