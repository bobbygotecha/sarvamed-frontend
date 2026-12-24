import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import 'admin_data.dart';
import 'admin_home.dart';
import 'admin_order_screen.dart' show riderStateLabel;
import 'admin_stores.dart' show parsePincodes;
import 'admin_ui.dart';

/// Delivery partners: online or not, busy, the cash each one holds (taken
/// from them with "Cash received"), add and edit, and their orders.
class AdminRidersPage extends ConsumerStatefulWidget {
  const AdminRidersPage({super.key});

  @override
  ConsumerState<AdminRidersPage> createState() => _AdminRidersPageState();
}

class _AdminRidersPageState extends ConsumerState<AdminRidersPage> {
  String _q = '';
  int _page = 1;
  bool _busy = false;

  (String, int) get _key => (_q, _page);

  Future<void> _edit(AdminRider? rider) async {
    final saved = await showRiderForm(context, ref, rider);
    if (saved && mounted) {
      ref.invalidate(adminRidersProvider);
      toast(context, tr(rider == null ? 'Rider added' : 'Rider saved'));
    }
  }

  Future<void> _cash(AdminRider r) async {
    final amount = r.cashToHandOverPaise;
    final ok = await showAdminConfirm(
      context,
      title: 'Cash received from the rider?',
      message: 'Confirm only once you have counted the cash. The rider’s balance goes back to ₹0.',
      rows: [('Rider', r.name), ('Amount', inr(amount))],
      action: tr('Mark {0} received').replaceAll('{0}', inr(amount)),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(adminRepoProvider).cashHandover(r.id, amount);
      if (mounted) toast(context, tr('{0} received from {1}').replaceAll('{0}', inr(amount)).replaceAll('{1}', r.name));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      ref.invalidate(adminRidersProvider);
      ref.invalidate(adminStatsProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  void _orders(AdminRider r) {
    ref.read(adminOrderQueryProvider.notifier).state = AdminOrderQuery(partnerId: r.id, partnerName: r.name);
    ref.read(adminTabProvider.notifier).state = AdminTab.orders;
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(adminRidersProvider(_key));
    Widget body;
    if (value.hasError && !value.hasValue) {
      body = ListView(padding: const EdgeInsets.all(16), children: [
        LoadError(value.error, onRetry: () => ref.invalidate(adminRidersProvider(_key))),
      ]);
    } else if (!value.hasValue) {
      body = ListView(padding: const EdgeInsets.all(16), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()]);
    } else {
      final p = value.requireValue;
      final total = p.items.fold<int>(0, (t, r) => t + r.cashToHandOverPaise);
      body = RefreshIndicator(
        onRefresh: () => ref.refresh(adminRidersProvider(_key).future),
        child: p.items.isEmpty
            ? ListView(children: [
                PartnerEmpty(
                  icon: Icons.two_wheeler_rounded,
                  title: _q.isEmpty ? 'No riders yet' : 'No riders found',
                  body: _q.isEmpty ? 'Add the first delivery partner.' : 'Try another name or number.',
                  action: _q.isEmpty ? 'Add rider' : null,
                  onAction: _q.isEmpty ? () => _edit(null) : null,
                ),
              ])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: p.items.length + 2,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return T(tr('{0} with riders on this page').replaceAll('{0}', inr(total)), size: 13, w: 700, color: kSub);
                  }
                  if (i == p.items.length + 1) return PagerBar(page: p.page, pages: p.pages, onPage: (n) => setState(() => _page = n));
                  final r = p.items[i - 1];
                  return _RiderCard(
                    rider: r,
                    busy: _busy,
                    onEdit: () => _edit(r),
                    onCash: () => _cash(r),
                    onOrders: () => _orders(r),
                  );
                },
              ),
      );
    }
    return AdminPage(
      title: 'Riders',
      actions: [
        TextButton.icon(
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add_rounded, color: kSapphire),
          label: Text(tr('Add rider'), style: ts(size: 14, w: 700, color: kSapphire)),
        ),
        const AdminMenuButton(),
      ],
      child: PartnerWidth(
        maxWidth: 900,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: AdminSearchField(
              hint: 'Rider name or mobile',
              onSearch: (q) => setState(() {
                _q = q;
                _page = 1;
              }),
            ),
          ),
          Expanded(child: body),
        ]),
      ),
    );
  }
}

class _RiderCard extends StatelessWidget {
  const _RiderCard({required this.rider, required this.busy, required this.onEdit, required this.onCash, required this.onOrders});
  final AdminRider rider;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onCash;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) {
    final r = rider;
    final cash = r.cashToHandOverPaise;
    return GestureDetector(
      onTap: onEdit,
      behavior: HitTestBehavior.opaque,
      child: Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: r.online ? kLive : kFaint, shape: BoxShape.circle),
            ),
            Expanded(child: T(r.name.isEmpty ? tr('Rider') : r.name, size: 16, w: 800, ellipsis: true)),
            if (!r.active)
              const AdminStatusPill('Switched off', tone: Tone.red)
            else if (r.busy)
              const AdminStatusPill('Busy', tone: Tone.amber)
            else
              AdminStatusPill(r.online ? 'Free' : 'Offline', tone: r.online ? Tone.green : Tone.neutral),
          ]),
          const SizedBox(height: 4),
          T([r.mobile, riderStateLabel(r)].where((x) => x.isNotEmpty).join(' · '), size: 13, color: kSub),
          if (r.servicePincodes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final p in r.servicePincodes) Pill(p, size: 11, h: 22)]),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: T(
                cash > 0 ? tr('Cash to hand over: {0}').replaceAll('{0}', inr(cash)) : tr('No cash to hand over'),
                size: 14,
                w: 700,
                color: cash > 0 ? kAmber : kSub,
              ),
            ),
            if (cash > 0) LinkButton('Cash received', size: 14, onTap: busy ? null : onCash),
          ]),
          Row(children: [
            LinkButton('Edit', size: 14, onTap: onEdit),
            LinkButton('See orders', size: 14, onTap: onOrders),
          ]),
        ]),
      ),
    );
  }
}

/// Adds a rider ([rider] null) or edits one. Returns true once saved.
Future<bool> showRiderForm(BuildContext context, WidgetRef ref, AdminRider? rider) {
  final r = rider;
  final name = TextEditingController(text: r?.name ?? '');
  final mobile = TextEditingController(text: r?.mobile ?? '');
  final pins = TextEditingController(text: (r?.servicePincodes ?? const []).join(', '));
  var active = r?.active ?? true;

  Future<bool> save() async {
    final list = parsePincodes(pins.text);
    String? problem;
    if (name.text.trim().isEmpty) {
      problem = 'Enter the rider’s name.';
    } else if (mobile.text.trim().length != 10) {
      problem = 'Enter a 10-digit mobile number.';
    } else if (list == null) {
      problem = 'Pincodes are six digits each, separated by commas.';
    }
    if (problem != null) {
      toast(context, tr(problem));
      return false;
    }
    if (r != null && r.active && !active) {
      final ok = await showAdminConfirm(
        context,
        title: 'Switch this rider off?',
        message: 'They can’t sign in or get offers. Deliveries they have now stay with them until you assign another rider.',
        rows: [('Rider', r.name), if (r.cashToHandOverPaise > 0) ('Cash they hold', inr(r.cashToHandOverPaise))],
        action: 'Switch off',
        destructive: true,
      );
      if (!ok) return false;
    }
    final body = <String, Object?>{
      'name': name.text.trim(),
      'mobile': mobile.text.trim(),
      'servicePincodes': list,
      'active': active,
    };
    try {
      final repo = ref.read(adminRepoProvider);
      if (r == null) {
        await repo.createRider(body);
      } else {
        await repo.updateRider(r.id, body);
      }
      return true;
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
      return false;
    }
  }

  return showAdminForm(
    context,
    title: r == null ? 'Add rider' : 'Edit rider',
    action: r == null ? 'Add rider' : 'Save',
    onSave: save,
    body: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NField(label: 'Name', controller: name),
      const SizedBox(height: 12),
      NField(
        label: 'Mobile number (signs in with this)',
        controller: mobile,
        prefix: '+91',
        keyboard: TextInputType.phone,
        formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
      ),
      const SizedBox(height: 12),
      NField(label: 'Delivers in (pincodes, separated by commas)', controller: pins, keyboard: TextInputType.number, hint: '364001, 364002'),
      const SizedBox(height: 8),
      AdminSwitchRow(
        label: 'Switched on',
        note: 'Off: the rider can’t sign in or get offers.',
        value: active,
        onChanged: (v) => set(() => active = v),
      ),
      const SizedBox(height: 4),
      const T('Online and busy are set by the rider in the app.', size: 13, color: kMuted),
    ]),
  );
}
