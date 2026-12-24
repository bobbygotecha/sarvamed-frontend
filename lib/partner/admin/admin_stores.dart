import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../native/kit/fields.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import 'admin_data.dart';
import 'admin_home.dart';
import 'admin_ui.dart';

/// Medical stores: search, add, edit (name, mobile, address, pincodes,
/// hours, open now, switched on), and see a store's orders.
class AdminStoresPage extends ConsumerStatefulWidget {
  const AdminStoresPage({super.key});

  @override
  ConsumerState<AdminStoresPage> createState() => _AdminStoresPageState();
}

class _AdminStoresPageState extends ConsumerState<AdminStoresPage> {
  String _q = '';
  int _page = 1;

  (String, int) get _key => (_q, _page);

  Future<void> _edit(AdminStore? store) async {
    final saved = await showStoreForm(context, ref, store);
    if (saved && mounted) {
      ref.invalidate(adminStoresProvider);
      ref.invalidate(adminStatsProvider);
      toast(context, tr(store == null ? 'Store added' : 'Store saved'));
    }
  }

  void _orders(AdminStore s) {
    ref.read(adminOrderQueryProvider.notifier).state = AdminOrderQuery(storeId: s.id, storeName: s.name);
    ref.read(adminTabProvider.notifier).state = AdminTab.orders;
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(adminStoresProvider(_key));
    Widget body;
    if (value.hasError && !value.hasValue) {
      body = ListView(padding: const EdgeInsets.all(16), children: [
        LoadError(value.error, onRetry: () => ref.invalidate(adminStoresProvider(_key))),
      ]);
    } else if (!value.hasValue) {
      body = ListView(padding: const EdgeInsets.all(16), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()]);
    } else {
      final p = value.requireValue;
      body = RefreshIndicator(
        onRefresh: () => ref.refresh(adminStoresProvider(_key).future),
        child: p.items.isEmpty
            ? ListView(children: [
                PartnerEmpty(
                  icon: Icons.storefront_outlined,
                  title: _q.isEmpty ? 'No stores yet' : 'No stores found',
                  body: _q.isEmpty ? 'Add the first medical store.' : 'Try another name or number.',
                  action: _q.isEmpty ? 'Add store' : null,
                  onAction: _q.isEmpty ? () => _edit(null) : null,
                ),
              ])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: p.items.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => i == p.items.length
                    ? PagerBar(page: p.page, pages: p.pages, onPage: (n) => setState(() => _page = n))
                    : _StoreCard(store: p.items[i], onEdit: () => _edit(p.items[i]), onOrders: () => _orders(p.items[i])),
              ),
      );
    }
    return AdminPage(
      title: 'Stores',
      actions: [
        TextButton.icon(
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add_rounded, color: kSapphire),
          label: Text(tr('Add store'), style: ts(size: 14, w: 700, color: kSapphire)),
        ),
        const AdminMenuButton(),
      ],
      child: PartnerWidth(
        maxWidth: 900,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: AdminSearchField(
              hint: 'Store name or mobile',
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

class _StoreCard extends StatelessWidget {
  const _StoreCard({required this.store, required this.onEdit, required this.onOrders});
  final AdminStore store;
  final VoidCallback onEdit;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) {
    final s = store;
    final hours = s.opensAt.isEmpty ? '' : '${s.opensAt} – ${s.closesAt}';
    return GestureDetector(
      onTap: onEdit,
      behavior: HitTestBehavior.opaque,
      child: Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: T(s.name.isEmpty ? tr('Store') : s.name, size: 16, w: 800, ellipsis: true)),
            if (!s.active)
              const AdminStatusPill('Switched off', tone: Tone.red)
            else
              AdminStatusPill(s.isOpen ? 'Open' : 'Closed', tone: s.isOpen ? Tone.green : Tone.amber),
          ]),
          const SizedBox(height: 4),
          T([s.mobile, if (hours.isNotEmpty) hours].where((x) => x.isNotEmpty).join(' · '), size: 13, color: kSub),
          if (s.address.isNotEmpty) T(s.address, size: 13, color: kSub, lh: 1.35),
          const SizedBox(height: 8),
          if (s.servedPincodes.isEmpty)
            const T('No delivery pincodes, so customers can’t order from this store.', size: 13, color: kRed, lh: 1.35)
          else
            Wrap(spacing: 6, runSpacing: 6, children: [for (final p in s.servedPincodes) Pill(p, size: 11, h: 22)]),
          Row(children: [
            LinkButton('Edit', size: 14, onTap: onEdit),
            LinkButton('See orders', size: 14, onTap: onOrders),
          ]),
        ]),
      ),
    );
  }
}

/// Pincodes typed as "364001, 364002" (spaces or commas): six digits each.
List<String>? parsePincodes(String text) {
  final parts = text.split(RegExp(r'[\s,]+')).where((p) => p.isNotEmpty).toList();
  if (parts.any((p) => !RegExp(r'^\d{6}$').hasMatch(p))) return null;
  return parts.toSet().toList();
}

/// "HH:MM" (24 hours), or empty.
bool validTime(String t) => t.isEmpty || RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(t);

/// Adds a store ([store] null) or edits one. Returns true once saved.
Future<bool> showStoreForm(BuildContext context, WidgetRef ref, AdminStore? store) {
  final s = store;
  final name = TextEditingController(text: s?.name ?? '');
  final mobile = TextEditingController(text: s?.mobile ?? '');
  final email = TextEditingController(text: s?.email ?? '');
  final line = TextEditingController(text: s?.addressLine ?? '');
  final area = TextEditingController(text: s?.area ?? '');
  final city = TextEditingController(text: s?.city ?? '');
  final pin = TextEditingController(text: s?.pincode ?? '');
  final pins = TextEditingController(text: (s?.pincodes ?? const []).join(', '));
  final opens = TextEditingController(text: s?.opensAt ?? '09:00');
  final closes = TextEditingController(text: s?.closesAt ?? '21:00');
  var isOpen = s?.isOpen ?? false;
  var active = s?.active ?? true;

  Future<bool> save() async {
    final list = parsePincodes(pins.text);
    String? problem;
    if (name.text.trim().isEmpty) {
      problem = 'Enter the store’s name.';
    } else if (mobile.text.trim().length != 10) {
      problem = 'Enter a 10-digit mobile number.';
    } else if (list == null) {
      problem = 'Pincodes are six digits each, separated by commas.';
    } else if (!validTime(opens.text.trim()) || !validTime(closes.text.trim())) {
      problem = 'Hours are like 09:00 and 21:30.';
    }
    if (problem != null) {
      toast(context, tr(problem));
      return false;
    }
    // Switching a store off: ask first.
    if (s != null && s.active && !active) {
      final ok = await showAdminConfirm(
        context,
        title: 'Switch this store off?',
        message: 'It gets no new orders and its staff can’t work on orders. Orders it has now stay with it until you move them.',
        rows: [('Store', s.name)],
        action: 'Switch off',
        destructive: true,
      );
      if (!ok) return false;
    }
    final body = <String, Object?>{
      'name': name.text.trim(),
      'mobile': mobile.text.trim(),
      if (email.text.trim().isNotEmpty) 'email': email.text.trim(),
      'locationDetails': {
        'addressLine': line.text.trim(),
        if (area.text.trim().isNotEmpty) 'area': area.text.trim(),
        'city': city.text.trim(),
        'pincode': pin.text.trim(),
      },
      'pincodes': list,
      'isOpen': isOpen,
      if (opens.text.trim().isNotEmpty) 'opensAt': opens.text.trim(),
      if (closes.text.trim().isNotEmpty) 'closesAt': closes.text.trim(),
      'active': active,
    };
    try {
      final repo = ref.read(adminRepoProvider);
      if (s == null) {
        await repo.createStore(body);
      } else {
        await repo.updateStore(s.id, body);
      }
      return true;
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
      return false;
    }
  }

  final digits = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)];
  return showAdminForm(
    context,
    title: s == null ? 'Add store' : 'Edit store',
    action: s == null ? 'Add store' : 'Save',
    onSave: save,
    body: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NField(label: 'Store name', controller: name),
      const SizedBox(height: 12),
      NField(label: 'Mobile number (signs in with this)', controller: mobile, prefix: '+91', keyboard: TextInputType.phone, formatters: digits),
      const SizedBox(height: 12),
      NField(label: 'Email (optional)', controller: email, keyboard: TextInputType.emailAddress),
      const SizedBox(height: 12),
      NField(label: 'Address', controller: line),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: NField(label: 'Area', controller: area)),
        const SizedBox(width: 12),
        Expanded(child: NField(label: 'City', controller: city)),
      ]),
      const SizedBox(height: 12),
      NField(
        label: 'Store pincode',
        controller: pin,
        keyboard: TextInputType.number,
        formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      ),
      const SizedBox(height: 12),
      NField(label: 'Also delivers to (pincodes, separated by commas)', controller: pins, keyboard: TextInputType.number, hint: '364001, 364002'),
      const SizedBox(height: 4),
      const T('The store’s own pincode is always served.', size: 13, color: kMuted),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: NField(label: 'Opens at', controller: opens, hint: '09:00', keyboard: TextInputType.datetime)),
        const SizedBox(width: 12),
        Expanded(child: NField(label: 'Closes at', controller: closes, hint: '21:00', keyboard: TextInputType.datetime)),
      ]),
      const SizedBox(height: 8),
      AdminSwitchRow(label: 'Open now', note: 'Takes new orders now.', value: isOpen, onChanged: (v) => set(() => isOpen = v)),
      AdminSwitchRow(
        label: 'Switched on',
        note: 'Off: the store can’t sign in or get orders.',
        value: active,
        onChanged: (v) => set(() => active = v),
      ),
    ]),
  );
}
