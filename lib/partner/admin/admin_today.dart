import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../native/kit/kit.dart';
import 'admin_data.dart';
import 'admin_home.dart';
import 'admin_orders.dart';
import 'admin_ui.dart';

/// Today at a glance: orders, deliveries, cancellations, stuck orders,
/// money, cash with riders, open stores and riders online. Tapping a number
/// opens the list behind it.
class AdminTodayPage extends ConsumerWidget {
  const AdminTodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);
    final now = ref.watch(clockProvider)();
    String n(int? v) => v == null ? '—' : '$v';
    String money(int? v) => v == null ? '—' : inr(v);
    void go(AdminTab t, {AdminOrderQuery? query}) {
      if (query != null) ref.read(adminOrderQueryProvider.notifier).state = query;
      ref.read(adminTabProvider.notifier).state = t;
    }

    final today = adminDay(now);
    Widget body;
    if (stats.hasError && !stats.hasValue) {
      body = ListView(padding: const EdgeInsets.all(20), children: [
        LoadError(stats.error, onRetry: () => ref.invalidate(adminStatsProvider)),
      ]);
    } else if (!stats.hasValue) {
      body = ListView(padding: const EdgeInsets.all(20), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()]);
    } else {
      final s = stats.requireValue;
      final tiles = [
        StatTile(
          label: 'Orders today',
          value: n(s.orders),
          icon: Icons.receipt_long_outlined,
          onTap: () => go(AdminTab.orders, query: AdminOrderQuery(from: today, to: today)),
        ),
        StatTile(
          label: 'Stuck',
          value: n(s.stuck),
          icon: Icons.warning_amber_rounded,
          alert: (s.stuck ?? 0) > 0,
          onTap: () => go(AdminTab.orders, query: const AdminOrderQuery(stuck: true)),
        ),
        StatTile(
          label: 'Delivered',
          value: n(s.delivered),
          icon: Icons.task_alt_rounded,
          onTap: () => go(AdminTab.orders, query: AdminOrderQuery(status: 'delivered', from: today, to: today)),
        ),
        StatTile(
          label: 'Cancelled',
          value: n(s.cancelled),
          icon: Icons.cancel_outlined,
          onTap: () => go(AdminTab.orders, query: AdminOrderQuery(status: 'cancelled', from: today, to: today)),
        ),
        StatTile(label: 'Sales (delivered)', value: money(s.gmvPaise), icon: Icons.currency_rupee_rounded),
        StatTile(
          label: 'Cash with riders',
          value: money(s.cashWithRidersPaise),
          icon: Icons.payments_outlined,
          onTap: () => go(AdminTab.riders),
        ),
        StatTile(label: 'Stores open', value: n(s.storesOpen), icon: Icons.storefront_outlined, onTap: () => go(AdminTab.stores)),
        StatTile(label: 'Riders online', value: n(s.ridersOnline), icon: Icons.two_wheeler_rounded, onTap: () => go(AdminTab.riders)),
      ];
      body = LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 1100 ? 4 : (c.maxWidth >= 640 ? 3 : 2);
        return RefreshIndicator(
          onRefresh: () => ref.refresh(adminStatsProvider.future),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (stats.hasError) ...[
              const T('Couldn’t refresh. Showing the last numbers.', size: 13, color: kSub),
              const SizedBox(height: 8),
            ],
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // Room for the label, the number and larger text sizes.
                mainAxisExtent: 128 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3),
              ),
              children: tiles,
            ),
            const SizedBox(height: 20),
            const AdminStuckPreview(),
          ]),
        );
      });
    }
    return AdminPage(
      title: 'Today',
      subtitle: tr('Updated at {0}').replaceAll('{0}', adminTime(now, now)),
      actions: [
        IconButton(tooltip: tr('Refresh'), icon: const Icon(Icons.refresh_rounded, color: kInk), onPressed: () => refreshAdmin(ref)),
        const AdminMenuButton(),
      ],
      child: body,
    );
  }
}

/// A day as the orders filter sends it: `YYYY-MM-DD` (local).
String adminDay(DateTime t) {
  final l = t.toLocal();
  return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
}

/// The first stuck orders, so the team sees them without leaving Today.
class AdminStuckPreview extends ConsumerWidget {
  const AdminStuckPreview({super.key});

  static const _query = AdminOrderQuery(stuck: true, pageSize: 5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stuck = ref.watch(adminOrdersProvider(_query));
    final now = ref.watch(clockProvider)();
    final rows = stuck.valueOrNull?.items ?? const <AdminOrder>[];
    return AdminSection(
      title: 'Stuck orders',
      trailing: rows.isEmpty
          ? null
          : LinkButton('See all', size: 14, onTap: () {
              ref.read(adminOrderQueryProvider.notifier).state = const AdminOrderQuery(stuck: true);
              ref.read(adminTabProvider.notifier).state = AdminTab.orders;
            }),
      child: stuck.hasError && !stuck.hasValue
          ? LoadError(stuck.error, onRetry: () => ref.invalidate(adminOrdersProvider(_query)))
          : !stuck.hasValue
              ? const SkeletonCard()
              : rows.isEmpty
                  ? const T('Nothing is stuck. Orders that wait too long at a step show here.', size: 14, color: kSub, lh: 1.4)
                  : Column(children: [
                      for (final o in rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AdminOrderCard(
                            order: o,
                            now: now,
                            onTap: () {
                              ref.read(adminOrderQueryProvider.notifier).state = const AdminOrderQuery(stuck: true);
                              ref.read(adminOpenOrderProvider.notifier).state = o.id;
                              ref.read(adminTabProvider.notifier).state = AdminTab.orders;
                            },
                          ),
                        ),
                    ]),
    );
  }
}
