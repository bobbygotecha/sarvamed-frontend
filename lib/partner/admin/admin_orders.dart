import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import '../pharmacy/pharmacy_data.dart' show statusLabel;
import 'admin_data.dart';
import 'admin_home.dart';
import 'admin_order_screen.dart';
import 'admin_today.dart' show adminDay;
import 'admin_ui.dart';

/// The order open beside the list (website) or about to open (phone).
final adminOpenOrderProvider = StateProvider<String?>((ref) => null);

/// Every order of every store, newest first, with filters (status, store,
/// rider, date, search) and a Stuck tab. On a wide screen the open order
/// shows beside the list.
class AdminOrdersPage extends ConsumerStatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  @override
  void initState() {
    super.initState();
    // An order picked on Today: open it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final id = ref.read(adminOpenOrderProvider);
      if (id != null && !adminTwoPane(context)) _push(id);
    });
  }

  void _push(String id) {
    ref.read(adminOpenOrderProvider.notifier).state = null;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminOrderScreen(orderId: id)));
  }

  void _open(String id) {
    if (adminTwoPane(context)) {
      ref.read(adminOpenOrderProvider.notifier).state = id;
    } else {
      _push(id);
    }
  }

  void _set(AdminOrderQuery q) => ref.read(adminOrderQueryProvider.notifier).state = q;

  @override
  Widget build(BuildContext context) {
    final twoPane = adminTwoPane(context);
    final query = ref.watch(adminOrderQueryProvider);
    final open = twoPane ? ref.watch(adminOpenOrderProvider) : null;
    final list = _OrderList(query: query, selected: open, onOpen: _open, onQuery: _set);
    final page = AdminPage(
      title: 'Orders',
      actions: [
        IconButton(
          tooltip: tr('Refresh'),
          icon: const Icon(Icons.refresh_rounded, color: kInk),
          onPressed: () => refreshAdmin(ref, orderId: open, people: false),
        ),
        const AdminMenuButton(),
      ],
      child: list,
    );
    if (!twoPane) return page;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(width: kAdminListWidth, child: page),
      const VerticalDivider(width: 1, color: kBorder),
      Expanded(
        child: open == null
            ? const Center(
                child: PartnerEmpty(
                  icon: Icons.receipt_long_rounded,
                  title: 'Choose an order',
                  body: 'Pick an order on the left to see its timeline and what you can do.',
                ),
              )
            : AdminOrderScreen(
                key: ValueKey(open),
                orderId: open,
                embedded: true,
                onClose: () => ref.read(adminOpenOrderProvider.notifier).state = null,
              ),
      ),
    ]);
  }
}

class _OrderList extends ConsumerWidget {
  const _OrderList({required this.query, required this.selected, required this.onOpen, required this.onQuery});
  final AdminOrderQuery query;
  final String? selected;
  final ValueChanged<String> onOpen;
  final ValueChanged<AdminOrderQuery> onQuery;

  static const _stuckCount = AdminOrderQuery(stuck: true, pageSize: 1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(adminOrdersProvider(query));
    final stuckTotal = ref.watch(adminOrdersProvider(_stuckCount)).valueOrNull?.total;
    final now = ref.watch(clockProvider)();
    final today = adminDay(now);
    final week = adminDay(now.subtract(const Duration(days: 6)));
    final dateLabel = query.from == null
        ? 'Any day'
        : (query.from == today && query.to == today ? 'Today' : (query.from == week && query.to == today ? 'Last 7 days' : 'Dates'));

    Widget body;
    if (value.hasError && !value.hasValue) {
      body = ListView(padding: const EdgeInsets.all(16), children: [
        LoadError(value.error, onRetry: () => ref.invalidate(adminOrdersProvider(query))),
      ]);
    } else if (!value.hasValue) {
      body = ListView(padding: const EdgeInsets.all(16), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()]);
    } else {
      final p = value.requireValue;
      body = RefreshIndicator(
        onRefresh: () => ref.refresh(adminOrdersProvider(query).future),
        child: p.items.isEmpty
            ? ListView(children: [
                query.stuck
                    ? const PartnerEmpty(
                        icon: Icons.task_alt_rounded,
                        title: 'Nothing is stuck',
                        body: 'Orders that wait too long at a step show here.',
                      )
                    : PartnerEmpty(
                        icon: Icons.search_off_rounded,
                        title: 'No orders found',
                        body: 'Try another search or fewer filters.',
                        action: 'Clear filters',
                        onAction: () => onQuery(const AdminOrderQuery()),
                      ),
              ])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: p.items.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == p.items.length) {
                    return Column(children: [
                      if (value.hasError) const T('Couldn’t refresh. Showing the last list.', size: 13, color: kSub),
                      PagerBar(page: p.page, pages: p.pages, onPage: (n) => onQuery(query.copyWith(page: n))),
                    ]);
                  }
                  final o = p.items[i];
                  return AdminOrderCard(order: o, now: now, selected: o.id == selected, onTap: () => onOpen(o.id));
                },
              ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: AdminSearchField(
          hint: 'Order number, patient or mobile',
          initial: query.q,
          onSearch: (q) => onQuery(query.copyWith(q: q)),
        ),
      ),
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), children: [
          AdminChip(label: 'All', selected: !query.stuck, onTap: () => onQuery(query.copyWith(stuck: false))),
          const SizedBox(width: 8),
          AdminChip(
            label: 'Stuck',
            selected: query.stuck,
            count: stuckTotal,
            alert: (stuckTotal ?? 0) > 0,
            onTap: () => onQuery(query.copyWith(stuck: true)),
          ),
          const SizedBox(width: 8),
          _MenuChip<String?>(
            label: query.status == null ? 'Any status' : statusLabel(query.status!),
            selected: query.status != null,
            items: [(null, 'Any status'), for (final s in adminOrderStatuses) (s, statusLabel(s))],
            onPick: (s) => onQuery(query.copyWith(status: s)),
          ),
          const SizedBox(width: 8),
          _MenuChip<String>(
            label: dateLabel,
            selected: query.from != null,
            items: const [('any', 'Any day'), ('today', 'Today'), ('week', 'Last 7 days')],
            onPick: (d) => onQuery(switch (d) {
              'today' => query.copyWith(from: today, to: today),
              'week' => query.copyWith(from: week, to: today),
              _ => query.copyWith(from: null, to: null),
            }),
          ),
          if (query.storeId != null) ...[
            const SizedBox(width: 8),
            AdminChip(
              label: query.storeName ?? tr('Store'),
              selected: true,
              onTap: () {},
              onClear: () => onQuery(query.copyWith(storeId: null, storeName: null)),
            ),
          ],
          if (query.partnerId != null) ...[
            const SizedBox(width: 8),
            AdminChip(
              label: query.partnerName ?? tr('Rider'),
              selected: true,
              onTap: () {},
              onClear: () => onQuery(query.copyWith(partnerId: null, partnerName: null)),
            ),
          ],
        ]),
      ),
      Expanded(child: body),
    ]);
  }
}

/// A chip that opens a short menu of choices.
class _MenuChip<V> extends StatelessWidget {
  const _MenuChip({required this.label, required this.selected, required this.items, required this.onPick});
  final String label;
  final bool selected;
  final List<(V, String)> items;
  final ValueChanged<V> onPick;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
        tooltip: tr(label),
        onSelected: (i) => onPick(items[i].$1),
        itemBuilder: (_) => [
          for (var i = 0; i < items.length; i++) PopupMenuItem(value: i, child: Text(tr(items[i].$2))),
        ],
        child: IgnorePointer(
          child: AdminChip(label: label, selected: selected, onTap: () {}),
        ),
      );
}

/// One order in the admin lists: number, status, stuck, patient, store and
/// rider, total and age.
class AdminOrderCard extends StatelessWidget {
  const AdminOrderCard({super.key, required this.order, required this.now, required this.onTap, this.selected = false});
  final AdminOrder order;
  final DateTime now;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final where = [o.storeName, if (o.partnerName.isNotEmpty) o.partnerName].where((s) => s.isNotEmpty).join(' · ');
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Card2(
        color: selected ? kBlueTint : Colors.white,
        border: o.stuck ? Border.all(color: kRed, width: 1.5) : (selected ? Border.all(color: kSapphire, width: 1.5) : null),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                T('#${o.shortId}', size: 15, w: 800),
                AdminStatusPill(statusLabel(o.status), tone: statusTone(o.status)),
                if (o.stuck) const AdminStatusPill('Stuck', tone: Tone.red),
              ]),
              const SizedBox(height: 4),
              T(o.patientName.isEmpty ? tr('Patient') : o.patientName, size: 14, color: kBody, ellipsis: true),
              if (where.isNotEmpty) T(where, size: 13, color: kSub, ellipsis: true),
              if (o.stuckReason.isNotEmpty) ...[
                const SizedBox(height: 4),
                T(stuckReasonLabel(o.stuckReason), size: 12, w: 700, color: kRed, lh: 1.3),
              ] else if (o.riderDeclined) ...[
                const SizedBox(height: 4),
                const T('Rider declined — assign another', size: 12, w: 700, color: kRed, lh: 1.3),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (o.totalPaise > 0) T(inr(o.totalPaise), size: 14, w: 800),
            T(o.createdAt == null && o.ageMinutes != null ? adminAgo(now.subtract(Duration(minutes: o.ageMinutes!)), now) : adminAgo(o.createdAt, now),
                size: 12, color: kMuted),
          ]),
        ]),
      ),
    );
  }
}
