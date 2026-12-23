import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import 'order_screen.dart';
import 'pharmacy_data.dart';
import 'pharmacy_home.dart';

/// Every order of the store, newest first, with a search by order number or
/// patient name.
class StoreHistoryScreen extends ConsumerStatefulWidget {
  const StoreHistoryScreen({super.key, this.pickOnly = false});

  /// Pops the tapped order's id instead of opening it (the wide queue opens
  /// it beside the list).
  final bool pickOnly;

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

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final now = ref.watch(clockProvider)();
    final shown = [
      for (final o in _orders)
        if (q.isEmpty || o.id.toLowerCase().contains(q) || o.shortId.toLowerCase().contains(q) || o.patientName.toLowerCase().contains(q)) o,
    ];
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: kInk,
        title: const T('History', size: 18, w: 800),
      ),
      body: PartnerWidth(
          child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: CupertinoSearchTextField(
            controller: _search,
            placeholder: tr('Order number or patient'),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: _error != null && _orders.isEmpty
              ? ListView(padding: const EdgeInsets.all(20), children: [
                  LoadError(_error, onRetry: () {
                    _more = true;
                    _load();
                  }),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: shown.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    if (i == shown.length) {
                      if (_loading) return const Padding(padding: EdgeInsets.all(16), child: CupertinoActivityIndicator());
                      if (_error != null) {
                        return Column(children: [
                          const T('Couldn’t load more orders.', size: 13, color: kSub, align: TextAlign.center),
                          LinkButton('Try again', size: 14, onTap: _load),
                        ]);
                      }
                      if (_more) return Center(child: LinkButton('Load more', onTap: _load));
                      if (shown.isNotEmpty) return const SizedBox.shrink();
                      return q.isEmpty
                          ? const PartnerEmpty(
                              icon: Icons.receipt_long_outlined,
                              title: 'No orders yet',
                              body: 'Every order of your store shows here once it comes in.',
                            )
                          : PartnerEmpty(
                              icon: Icons.search_off_rounded,
                              title: 'No orders found',
                              body: 'Try the order number or another spelling of the name.',
                              action: 'Clear search',
                              onAction: () => setState(_search.clear),
                            );
                    }
                    final o = shown[i];
                    return StoreOrderCard(
                      order: o,
                      now: now,
                      onTap: () => widget.pickOnly
                          ? Navigator.of(context).pop(o.id)
                          : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StoreOrderScreen(orderId: o.id))),
                    );
                  },
                ),
        ),
      ])),
    );
  }
}
