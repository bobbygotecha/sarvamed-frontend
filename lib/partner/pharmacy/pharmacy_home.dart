import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../order_alert.dart';
import '../partner_layout.dart';
import '../partner_providers.dart';
import '../push.dart';
import '../web/browser_alerts.dart';
import 'history_screen.dart';
import 'order_screen.dart';
import 'pharmacy_data.dart';
import 'store_settings_screen.dart';

/// The tab names, in [QueueTab] order.
const queueTabLabels = ['New', 'Waiting for customer', 'To pack', 'Out for delivery', 'Done'];

/// The queue refreshes this often even without live events. The website
/// has no live events, so it asks more often.
const _refreshEvery = kIsWeb ? Duration(seconds: 15) : Duration(seconds: 30);

/// The store's order queue: new prescriptions first, with how long each has
/// waited (red after [lateAfterMinutes]). Rings for a new prescription and
/// for a rider who declined. On a wide screen (the counter PC) the open
/// order shows beside the queue.
class PharmacyHome extends ConsumerStatefulWidget {
  const PharmacyHome({super.key, this.initialTab = QueueTab.fresh});
  final QueueTab initialTab;

  @override
  ConsumerState<PharmacyHome> createState() => _PharmacyHomeState();
}

class _PharmacyHomeState extends ConsumerState<PharmacyHome> {
  late QueueTab _tab = widget.initialTab;
  Timer? _timer;

  /// The order open beside the queue (two panes only).
  String? _selected;

  /// New prescriptions and declined offers already rung for; null until the
  /// first load, which never rings.
  Set<String>? _rungNew;
  Set<String>? _rungDeclined;

  String _browserPermission = browserNotificationPermission();

  @override
  void initState() {
    super.initState();
    // Refresh now and then even without live events (and keep wait times current).
    _timer = Timer.periodic(_refreshEvery, (_) {
      if (mounted) ref.invalidate(storeQueueProvider);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pending = ref.read(pushOpenedOrderProvider);
      if (pending != null) _openFromPush(pending);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _open(String id) {
    if (partnerTwoPane(context)) {
      setState(() => _selected = id);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StoreOrderScreen(orderId: id)));
  }

  void _openFromPush(String id) {
    ref.read(pushOpenedOrderProvider.notifier).state = null;
    Navigator.of(context).popUntil((r) => r.isFirst);
    _open(id);
  }

  /// Rings for prescriptions and declines that were not there before.
  void _ringForNew(List<StoreOrder> orders) {
    final fresh = {for (final o in orders) if (o.status == 'uploaded') o.id};
    final declined = {for (final o in orders) if (o.riderDeclined) o.id};
    final knewNew = _rungNew;
    final knewDeclined = _rungDeclined;
    _rungNew = {...?knewNew, ...fresh};
    _rungDeclined = {...?knewDeclined, ...declined};
    if (knewNew == null || knewDeclined == null) return;
    final alert = ref.read(orderAlertProvider);
    final newOnes = [for (final o in orders) if (fresh.contains(o.id) && !knewNew.contains(o.id)) o];
    final declinedOnes = [for (final o in orders) if (declined.contains(o.id) && !knewDeclined.contains(o.id)) o];
    if (newOnes.isNotEmpty) {
      final o = newOnes.first;
      unawaited(alert.ring(
        title: newOnes.length == 1 ? tr('New prescription') : tr('{0} new prescriptions').replaceAll('{0}', '${newOnes.length}'),
        body: tr('#{0} · {1}').replaceAll('{0}', o.shortId).replaceAll('{1}', o.patientName.isEmpty ? tr('Patient') : o.patientName),
        onOpen: () => _open(o.id),
      ));
    } else if (declinedOnes.isNotEmpty) {
      final o = declinedOnes.first;
      unawaited(alert.ring(
        title: tr('Rider declined — assign another'),
        body: tr('#{0} · {1}').replaceAll('{0}', o.shortId).replaceAll('{1}', o.patientName.isEmpty ? tr('Patient') : o.patientName),
        onOpen: () => _open(o.id),
      ));
    }
  }

  void _refreshFor(String? orderId) {
    ref.invalidate(storeQueueProvider);
    if (orderId != null) ref.invalidate(storeOrderProvider(orderId));
  }

  Future<void> _allowAlerts() async {
    await requestBrowserNotifications();
    if (mounted) setState(() => _browserPermission = browserNotificationPermission());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(partnerEventsProvider, (_, next) {
      final e = next.valueOrNull;
      if (e == null) return;
      _refreshFor(e.orderId);
      if (isDeclineEvent(e.name, e.data)) toast(context, tr('Rider declined — assign another'));
    });
    ref.listen(partnerPushMessagesProvider, (_, next) {
      final m = next.valueOrNull;
      if (m == null) return;
      final id = m['orderId'];
      _refreshFor(id == null ? null : '$id');
    });
    ref.listen(pushOpenedOrderProvider, (_, id) {
      if (id != null) _openFromPush(id);
    });
    ref.listen(storeQueueProvider, (_, next) {
      final orders = next.valueOrNull;
      if (orders != null && !next.isLoading) _ringForNew(orders);
    });
    final queue = ref.watch(storeQueueProvider);
    final now = ref.watch(clockProvider)();
    final twoPane = partnerTwoPane(context);
    final list = _Queue(
      tab: _tab,
      queue: queue,
      now: now,
      selected: twoPane ? _selected : null,
      onTab: (t) => setState(() => _tab = t),
      onOpen: (o) => _open(o.id),
      header: kIsWeb && _browserPermission == 'default' ? _AlertsBanner(onAllow: _allowAlerts) : null,
    );
    final top = _TopBar(onHistory: () async {
      final id = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => StoreHistoryScreen(pickOnly: twoPane)));
      if (id != null && mounted) _open(id);
    });
    if (!twoPane) {
      return Scaffold(
        backgroundColor: kBg,
        body: SafeArea(bottom: false, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, Expanded(child: list)])),
      );
    }
    final selected = _selected;
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        bottom: false,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 440, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, Expanded(child: list)])),
          const VerticalDivider(width: 1, color: kBorder),
          Expanded(
            child: selected == null
                ? const Center(
                    child: PartnerEmpty(
                      icon: Icons.receipt_long_rounded,
                      title: 'Choose an order',
                      body: 'Pick an order on the left to see the prescription and the next step.',
                    ),
                  )
                : StoreOrderScreen(key: ValueKey(selected), orderId: selected, embedded: true, onClose: () => setState(() => _selected = null)),
          ),
        ]),
      ),
    );
  }
}

/// A rider declined or let the offer run out (`partner_declined`, as the
/// event's name or its `event` / `type`).
bool isDeclineEvent(String name, Map<String, dynamic> data) =>
    name == 'partner_declined' || data['event'] == 'partner_declined' || data['type'] == 'partner_declined';

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onHistory});
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
        child: Row(children: [
          const Expanded(child: T('Orders', size: 28, w: 800)),
          IconButton(
            tooltip: tr('History'),
            icon: const Icon(Icons.history_rounded, color: kInk),
            onPressed: onHistory,
          ),
          IconButton(
            tooltip: tr('Store settings'),
            icon: const Icon(Icons.storefront_rounded, color: kInk),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StoreSettingsScreen())),
          ),
        ]),
      );
}

class _AlertsBanner extends StatelessWidget {
  const _AlertsBanner({required this.onAllow});
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Card2(
          color: kAmberTint,
          shadow: null,
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(children: [
            const Icon(Icons.notifications_active_outlined, color: kAmber),
            const SizedBox(width: 10),
            const Expanded(child: T('Keep this tab open. Turn on alerts to hear and see new orders.', size: 13, lh: 1.35, color: kInk2)),
            LinkButton('Turn on alerts', size: 14, onTap: onAllow),
          ]),
        ),
      );
}

class _Queue extends ConsumerWidget {
  const _Queue({
    required this.tab,
    required this.queue,
    required this.now,
    required this.selected,
    required this.onTab,
    required this.onOpen,
    this.header,
  });
  final QueueTab tab;
  final AsyncValue<List<StoreOrder>> queue;
  final DateTime now;
  final String? selected;
  final ValueChanged<QueueTab> onTab;
  final ValueChanged<StoreOrder> onOpen;
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = queue.valueOrNull ?? const <StoreOrder>[];
    final shown = orders.where((o) => o.tab == tab).toList()
      ..sort((a, b) => tab == QueueTab.fresh
          ? (a.createdAt ?? now).compareTo(b.createdAt ?? now) // oldest waiting first
          : (b.createdAt ?? now).compareTo(a.createdAt ?? now));
    Widget body;
    if (queue.hasError && !queue.hasValue) {
      body = ListView(padding: const EdgeInsets.all(20), children: [
        LoadError(queue.error, onRetry: () => ref.invalidate(storeQueueProvider)),
      ]);
    } else if (!queue.hasValue) {
      body = ListView(padding: const EdgeInsets.all(20), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()]);
    } else if (shown.isEmpty) {
      body = ListView(children: [_empty(tab)]);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: shown.length + (queue.hasError ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          if (i == shown.length) return const _StaleNote();
          return StoreOrderCard(order: shown[i], now: now, selected: shown[i].id == selected, onTap: () => onOpen(shown[i]));
        },
      );
    }
    return PartnerWidth(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (header != null) header!,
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
                    selected: t == tab,
                    alert: (t == QueueTab.fresh && orders.any((o) => o.isLate(now))) ||
                        orders.any((o) => o.tab == t && o.riderDeclined),
                    onTap: () => onTab(t),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(child: RefreshIndicator(onRefresh: () => ref.refresh(storeQueueProvider.future), child: body)),
      ]),
    );
  }

  static Widget _empty(QueueTab t) => switch (t) {
        QueueTab.fresh => const PartnerEmpty(
            icon: Icons.inbox_rounded,
            title: 'No new prescriptions',
            body: 'New orders show here with a sound.',
          ),
        QueueTab.waiting => const PartnerEmpty(
            icon: Icons.hourglass_empty_rounded,
            title: 'No orders waiting for the customer',
            body: 'Orders you have priced wait here until the customer approves or pays.',
          ),
        QueueTab.toPack => const PartnerEmpty(
            icon: Icons.inventory_2_outlined,
            title: 'Nothing to pack right now',
            body: 'Approved and paid orders show here.',
          ),
        QueueTab.outForDelivery => const PartnerEmpty(
            icon: Icons.two_wheeler_rounded,
            title: 'No orders out for delivery',
            body: 'Packed orders show here until the rider delivers them.',
          ),
        QueueTab.done => const PartnerEmpty(
            icon: Icons.task_alt_rounded,
            title: 'No finished orders yet',
            body: 'Finished orders show here. See History for older ones.',
          ),
      };
}

/// The list is from the last refresh: the newest one failed.
class _StaleNote extends StatelessWidget {
  const _StaleNote();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(8),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.cloud_off_rounded, size: 16, color: kAmber),
          SizedBox(width: 6),
          Flexible(child: T('Couldn’t refresh. Showing the last list.', size: 13, color: kSub)),
        ]),
      );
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

/// One order in a list: number, patient, status and wait time, and whether
/// a rider declined it or has yet to accept.
class StoreOrderCard extends StatelessWidget {
  const StoreOrderCard({super.key, required this.order, required this.now, required this.onTap, this.selected = false});
  final StoreOrder order;
  final DateTime now;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isLate = order.isLate(now);
    final mins = order.waitMinutes(now);
    final waiting = order.tab == QueueTab.fresh;
    final declined = order.riderDeclined;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Card2(
        color: selected ? kBlueTint : Colors.white,
        border: isLate || declined ? Border.all(color: kRed, width: 1.5) : (selected ? Border.all(color: kSapphire, width: 1.5) : null),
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
              if (declined) ...[
                const SizedBox(height: 6),
                const _Tag('Rider declined — assign another', bg: kRedTint, fg: kRed),
              ] else if (order.waitingForRider) ...[
                const SizedBox(height: 6),
                const _Tag('Waiting for rider to accept', bg: kAmberTint, fg: kAmber),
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

/// A short coloured note on a card; wraps onto a second line when narrow.
class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.bg, required this.fg});
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
        child: T(text, size: 12, w: 700, color: fg, lh: 1.3),
      );
}
