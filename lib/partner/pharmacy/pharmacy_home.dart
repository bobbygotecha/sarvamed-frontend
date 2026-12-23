import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_providers.dart';
import '../push.dart';
import 'history_screen.dart';
import 'order_screen.dart';
import 'pharmacy_data.dart';
import 'store_settings_screen.dart';

/// The tab names, in [QueueTab] order.
const queueTabLabels = ['New', 'Waiting for customer', 'To pack', 'Out for delivery', 'Done'];

/// The store's order queue: new prescriptions first, with how long each has
/// waited (red after [lateAfterMinutes]).
class PharmacyHome extends ConsumerStatefulWidget {
  const PharmacyHome({super.key, this.initialTab = QueueTab.fresh});
  final QueueTab initialTab;

  @override
  ConsumerState<PharmacyHome> createState() => _PharmacyHomeState();
}

class _PharmacyHomeState extends ConsumerState<PharmacyHome> {
  late QueueTab _tab = widget.initialTab;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Refresh now and then even without live events (and keep wait times current).
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) ref.invalidate(storeQueueProvider);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(registerPartnerDevice(ref));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _open(StoreOrder o) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StoreOrderScreen(orderId: o.id)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(partnerEventsProvider, (_, next) {
      final e = next.valueOrNull;
      if (e == null) return;
      ref.invalidate(storeQueueProvider);
      final id = e.orderId;
      if (id != null) ref.invalidate(storeOrderProvider(id));
    });
    final queue = ref.watch(storeQueueProvider);
    final now = ref.watch(clockProvider)();
    final orders = queue.valueOrNull ?? const <StoreOrder>[];
    final shown = orders.where((o) => o.tab == _tab).toList()
      ..sort((a, b) => _tab == QueueTab.fresh
          ? (a.createdAt ?? now).compareTo(b.createdAt ?? now) // oldest waiting first
          : (b.createdAt ?? now).compareTo(a.createdAt ?? now));
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
            child: Row(children: [
              const Expanded(child: T('Orders', size: 28, w: 800)),
              IconButton(
                tooltip: tr('History'),
                icon: const Icon(Icons.history_rounded, color: kInk),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreHistoryScreen())),
              ),
              IconButton(
                tooltip: tr('Store settings'),
                icon: const Icon(Icons.storefront_rounded, color: kInk),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreSettingsScreen())),
              ),
            ]),
          ),
          SizedBox(
            height: 48,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(children: [
                for (final t in QueueTab.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _TabChip(
                      label: queueTabLabels[t.index],
                      count: orders.where((o) => o.tab == t).length,
                      selected: t == _tab,
                      alert: t == QueueTab.fresh && orders.any((o) => o.isLate(now)),
                      onTap: () => setState(() => _tab = t),
                    ),
                  ),
              ]),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(storeQueueProvider.future),
              child: queue.hasError && !queue.hasValue
                  ? ListView(padding: const EdgeInsets.all(20), children: [
                      LoadError(queue.error, onRetry: () => ref.invalidate(storeQueueProvider)),
                    ])
                  : !queue.hasValue
                      ? ListView(padding: const EdgeInsets.all(20), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()])
                      : shown.isEmpty
                          ? ListView(padding: const EdgeInsets.all(32), children: [
                              T(_emptyText(_tab), size: 15, color: kSub, align: TextAlign.center),
                            ])
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                              itemCount: shown.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) => StoreOrderCard(order: shown[i], now: now, onTap: () => _open(shown[i])),
                            ),
            ),
          ),
        ]),
      ),
    );
  }

  static String _emptyText(QueueTab t) => switch (t) {
        QueueTab.fresh => 'No new prescriptions. New orders show here with a sound.',
        QueueTab.waiting => 'No orders waiting for the customer.',
        QueueTab.toPack => 'Nothing to pack right now.',
        QueueTab.outForDelivery => 'No orders out for delivery.',
        QueueTab.done => 'Finished orders show here. See History for older ones.',
      };
}

class _TabChip extends StatelessWidget {
  const _TabChip({required this.label, required this.count, required this.selected, required this.alert, required this.onTap});
  final String label;
  final int count;
  final bool selected;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? kSapphire : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: selected ? kSapphire : kBorder),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              T(label, size: 14, w: 700, color: selected ? Colors.white : kInk),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: alert ? kRed : (selected ? kWhite16 : kBlueTint), borderRadius: BorderRadius.circular(999)),
                  child: T('$count', size: 12, w: 800, color: alert || selected ? Colors.white : kSapphire),
                ),
              ],
            ]),
          ),
        ),
      );
}

/// One order in a list: number, patient, status and wait time.
class StoreOrderCard extends StatelessWidget {
  const StoreOrderCard({super.key, required this.order, required this.now, required this.onTap});
  final StoreOrder order;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLate = order.isLate(now);
    final mins = order.waitMinutes(now);
    final waiting = order.tab == QueueTab.fresh;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Card2(
        border: isLate ? Border.all(color: kRed, width: 1.5) : null,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                T('#${order.shortId}', size: 15, w: 800),
                const SizedBox(width: 8),
                Pill(statusLabel(order.status), size: 11, h: 22),
              ]),
              const SizedBox(height: 4),
              T(order.patientName.isEmpty ? tr('Patient') : order.patientName, size: 14, color: kBody, ellipsis: true),
              if (order.itemCount > 0 && order.status != 'uploaded') ...[
                const SizedBox(height: 2),
                T(tr('{0} medicines · ₹{1}').replaceAll('{0}', '${order.itemCount}').replaceAll('{1}', order.total), size: 13, color: kSub),
              ],
            ]),
          ),
          if (waiting)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              T(_waitText(mins), size: 13, w: 800, color: isLate ? kRed : kSub),
              if (isLate) const T('Late', size: 12, w: 800, color: kRed),
            ])
          else
            const Icon(Icons.chevron_right_rounded, color: kMuted),
        ]),
      ),
    );
  }

  static String _waitText(int mins) {
    if (mins < 1) return tr('Just now');
    if (mins < 60) return tr('{0} min').replaceAll('{0}', '$mins');
    return tr('{0} h {1} min').replaceAll('{0}', '${mins ~/ 60}').replaceAll('{1}', '${mins % 60}');
  }
}
