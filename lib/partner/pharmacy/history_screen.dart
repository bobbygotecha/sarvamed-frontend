import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../../native/kit/scenes.dart' show SwaraEmpty;
import '../../native/kit/search_header.dart';
import '../partner_shell.dart';
import 'order_screen.dart';
import 'pharmacy_data.dart';
import 'pharmacy_home.dart';

/// Matches an order's number or the patient's name.
bool storeOrderMatches(StoreOrder o, String query) {
  final q = query.trim().toLowerCase();
  return q.isEmpty || o.id.toLowerCase().contains(q) || o.shortId.toLowerCase().contains(q) || o.patientName.toLowerCase().contains(q);
}

/// "Today", "Yesterday" or "23 Dec", for grouping orders by day.
String storeDayLabel(DateTime d, DateTime now) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final l = d.toLocal();
  final n = now.toLocal();
  final day = DateTime(l.year, l.month, l.day);
  final today = DateTime(n.year, n.month, n.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return tr('Today');
  if (diff == 1) return tr('Yesterday');
  return '${l.day} ${tr(m[l.month - 1])}${l.year == n.year ? '' : ' ${l.year}'}';
}

/// Every order of the store, newest first and grouped by day (as the
/// customer's past orders), with a search by order number or patient name.
class StoreHistoryScreen extends ConsumerStatefulWidget {
  const StoreHistoryScreen({super.key, this.pickOnly = false, this.inTab = false, this.onOpen});

  /// Pops the tapped order's id instead of opening it (the wide queue opens
  /// it beside the list).
  final bool pickOnly;

  /// The History tab of the pharmacy's screens: a large title, no back.
  final bool inTab;

  /// Opens a tapped order (the tab lets the home decide where).
  final ValueChanged<String>? onOpen;

  @override
  ConsumerState<StoreHistoryScreen> createState() => _StoreHistoryScreenState();
}

class _StoreHistoryScreenState extends ConsumerState<StoreHistoryScreen> {
  final _search = TextEditingController();
  final List<StoreOrder> _orders = [];
  int _page = 0;
  bool _more = true;
  bool _loading = false;
  Object? _error;

  static const _pageSize = 50;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || !_more) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(pharmacyRepoProvider).list(page: _page + 1, pageSize: _pageSize);
      if (!mounted) return;
      setState(() {
        _page++;
        _orders.addAll(rows);
        _more = rows.length == _pageSize;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _orders.clear();
      _page = 0;
      _more = true;
    });
    await _load();
  }

  void _tap(StoreOrder o) {
    if (widget.pickOnly) {
      Navigator.of(context).pop(o.id);
    } else if (widget.onOpen != null) {
      widget.onOpen!(o.id);
    } else {
      Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => StoreOrderScreen(orderId: o.id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim();
    final now = ref.watch(clockProvider)();
    final shown = [for (final o in _orders) if (storeOrderMatches(o, q)) o];
    // grouped by the day each came in, newest first (as the server sends them)
    final days = <String, List<StoreOrder>>{};
    for (final o in shown) {
      days.putIfAbsent(o.createdAt == null ? '' : storeDayLabel(o.createdAt!, now), () => []).add(o);
    }
    final field = LiquidGlass(
      height: 48,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
      child: Row(children: [
        const Icon(Icons.search_rounded, size: 21, color: kSub),
        const SizedBox(width: 10),
        Expanded(
          child: Material(
            type: MaterialType.transparency,
            child: TextField(
              scrollPadding: kFieldScrollPadding,
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              style: ts(size: 16),
              cursorColor: kSapphire,
              decoration: InputDecoration.collapsed(hintText: tr('Order number or patient'), hintStyle: ts(size: 16, color: kMuted)),
            ),
          ),
        ),
        if (q.isNotEmpty)
          Tap(
            scale: 0.88,
            label: 'Clear search',
            onTap: () => setState(_search.clear),
            child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.cancel_rounded, size: 20, color: kFaint)),
          ),
      ]),
    );
    return NScreen(
      header: widget.inTab ? null : const TopBar(title: 'History', titleSize: 19, sub: 'Every order of your store'),
      headerHeight: widget.inTab ? 0 : 84,
      extraBottom: PartnerShellScope.footerOf(context),
      onRefresh: _refresh,
      slivers: [
        if (widget.inTab) box(const PartnerTitle('History', sub: 'Every order of your store'), t: 22),
        box(field, t: widget.inTab ? 16 : 4),
        if (_error != null && _orders.isEmpty)
          box(LoadError(_error, onRetry: () {
            _more = true;
            _load();
          }), t: 16)
        else if (_orders.isEmpty && _loading) ...[
          box(const SkeletonCard(lines: 3), t: 16),
          box(const SkeletonCard(lines: 3), t: 12),
        ] else if (shown.isEmpty && !_loading && !_more)
          box(
            q.isEmpty
                ? const SwaraEmpty('No orders yet', body: 'Every order of your store shows here once it comes in.', frames: SwaraEmpty.relaxed)
                : Column(children: [
                    const SwaraEmpty('No orders found', body: 'Try the order number or another spelling of the name.'),
                    LinkButton('Clear search', size: 14, onTap: () => setState(_search.clear)),
                  ]),
            t: 8,
          )
        else
          for (final e in days.entries) ...[
            box(Label(e.key.isEmpty ? '${shown.length}' : '${e.key.toUpperCase()} · ${e.value.length}'), t: 22),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              sliver: SliverList.separated(
                itemCount: e.value.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) => StoreOrderCard(order: e.value[i], now: now, onTap: () => _tap(e.value[i])),
              ),
            ),
          ],
        if (_orders.isNotEmpty) box(_footer(), t: 12),
      ],
    );
  }

  Widget _footer() {
    if (_loading) return const Padding(padding: EdgeInsets.all(16), child: CupertinoActivityIndicator());
    if (_error != null) {
      return Column(children: [
        const T('Couldn’t load more orders.', size: 13, color: kSub, align: TextAlign.center),
        LinkButton('Try again', size: 14, onTap: _load),
      ]);
    }
    if (_more) return Center(child: LinkButton('Load more', onTap: _load));
    return const SizedBox.shrink();
  }
}

/// The footer's search: every order of the store, by order number or
/// patient, as the customer app searches its orders.
class StoreOrderSearch extends ConsumerStatefulWidget {
  const StoreOrderSearch({super.key});

  @override
  ConsumerState<StoreOrderSearch> createState() => _StoreOrderSearchState();
}

class _StoreOrderSearchState extends ConsumerState<StoreOrderSearch> {
  final _qc = TextEditingController();
  String _q = '';
  late Future<List<StoreOrder>> _all = _fetch();

  Future<List<StoreOrder>> _fetch() async {
    final queue = ref.read(storeQueueProvider).valueOrNull ?? const <StoreOrder>[];
    final older = await ref.read(pharmacyRepoProvider).list(page: 1, pageSize: 100);
    final seen = <String>{};
    return [for (final o in [...queue, ...older]) if (seen.add(o.id)) o];
  }

  @override
  void dispose() {
    _qc.dispose();
    super.dispose();
  }

  void _open(StoreOrder o) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => StoreOrderScreen(orderId: o.id)));
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    return NScreen(
      bottom: SearchHeader(controller: _qc, hint: 'Search orders', onChanged: (v) => setState(() => _q = v.trim())),
      slivers: [
        box(const T('Orders', size: 28, w: 800, ls: -0.025), t: 22),
        if (_q.isEmpty)
          box(const T('Search by order number or patient name', size: 14, color: kSub), t: 14)
        else
          SliverToBoxAdapter(
            child: FutureBuilder<List<StoreOrder>>(
              future: _all,
              builder: (c, snap) {
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: LoadError(snap.error, onRetry: () => setState(() => _all = _fetch())),
                  );
                }
                final all = snap.data;
                if (all == null) return const Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator());
                final hits = [for (final o in all) if (storeOrderMatches(o, _q)) o];
                if (hits.isEmpty) return const SwaraEmpty('No orders match', body: 'Try the order number or another spelling of the name.');
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: VStack(gap: 12, [
                    T(hits.length == 1 ? tr('1 order') : tr('{0} orders').replaceAll('{0}', '${hits.length}'), size: 13, w: 700, color: kSub),
                    for (final o in hits) StoreOrderCard(order: o, now: now, onTap: () => _open(o)),
                  ]),
                );
              },
            ),
          ),
      ],
    );
  }
}
