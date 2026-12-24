import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart' show languages, setLanguage;
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../../native/kit/kit.dart';
import '../partner_layout.dart';
import '../partner_providers.dart';
import '../push.dart';
import 'admin_data.dart';
import 'admin_order_screen.dart';
import 'admin_orders.dart';
import 'admin_ui.dart';
import 'admin_riders.dart';
import 'admin_stores.dart';
import 'admin_today.dart';

/// The pages of the admin screens, in order.
enum AdminTab { today, orders, stores, riders }

const adminTabLabels = ['Today', 'Orders', 'Stores', 'Riders'];

const _adminTabIcons = [Icons.space_dashboard_outlined, Icons.receipt_long_outlined, Icons.storefront_outlined, Icons.two_wheeler_rounded];

/// The page that is open; other pages switch it (a store's "See orders").
final adminTabProvider = StateProvider<AdminTab>((ref) => AdminTab.today);

/// Refreshes this often without live events (the website never has them).
const _refreshEvery = kIsWeb ? Duration(seconds: 15) : Duration(seconds: 30);

/// The SarvaMed team's screens: today's numbers, every order (with the
/// stuck ones apart), stores and riders. Made for the website on a desktop
/// (a side menu, and list and detail side by side from 1000 px); works on a
/// phone with a bar of tabs at the bottom.
class AdminHome extends ConsumerStatefulWidget {
  const AdminHome({super.key});

  @override
  ConsumerState<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends ConsumerState<AdminHome> {
  Timer? _timer;

  /// A tapped admin alert (ops.order_waiting, ops.no_rider): open its order.
  void _openFromPush(String id) {
    ref.read(pushOpenedOrderProvider.notifier).state = null;
    Navigator.of(context).popUntil((r) => r.isFirst);
    ref.read(adminOpenOrderProvider.notifier).state = id;
    ref.read(adminTabProvider.notifier).state = AdminTab.orders;
    if (!adminTwoPane(context)) {
      ref.read(adminOpenOrderProvider.notifier).state = null;
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdminOrderScreen(orderId: id)));
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final pending = ref.read(pushOpenedOrderProvider);
      if (pending != null) _openFromPush(pending);
    });
    _timer = Timer.periodic(_refreshEvery, (_) {
      if (mounted) refreshAdmin(ref, people: ref.read(adminTabProvider) != AdminTab.orders);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Live updates (the app; the website polls): reload what changed.
    ref.listen(partnerEventsProvider, (_, next) {
      final e = next.valueOrNull;
      if (e != null) refreshAdmin(ref, orderId: e.orderId);
    });
    ref.listen(partnerPushMessagesProvider, (_, next) {
      final m = next.valueOrNull;
      if (m != null) refreshAdmin(ref, orderId: m['orderId'] == null ? null : '${m['orderId']}');
    });
    ref.listen(pushOpenedOrderProvider, (_, id) {
      if (id != null) _openFromPush(id);
    });
    final tab = ref.watch(adminTabProvider);
    final wide = MediaQuery.sizeOf(context).width >= kPartnerTwoPaneWidth;
    final page = switch (tab) {
      AdminTab.today => const AdminTodayPage(),
      AdminTab.orders => const AdminOrdersPage(),
      AdminTab.stores => const AdminStoresPage(),
      AdminTab.riders => const AdminRidersPage(),
    };
    void go(AdminTab t) => ref.read(adminTabProvider.notifier).state = t;
    if (!wide) {
      return Scaffold(
        backgroundColor: kBg,
        body: SafeArea(bottom: false, child: page),
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          indicatorColor: kBlueTint,
          selectedIndex: tab.index,
          onDestinationSelected: (i) => go(AdminTab.values[i]),
          destinations: [
            for (final t in AdminTab.values)
              NavigationDestination(icon: Icon(_adminTabIcons[t.index], color: kInk2), label: tr(adminTabLabels[t.index])),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: 232, child: _SideMenu(tab: tab, onTab: go)),
          const VerticalDivider(width: 1, color: kBorder),
          Expanded(child: page),
        ]),
      ),
    );
  }
}

/// The website's side menu: the pages, who is signed in, language and
/// sign-out.
class _SideMenu extends ConsumerWidget {
  const _SideMenu({required this.tab, required this.onTab});
  final AdminTab tab;
  final ValueChanged<AdminTab> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(partnerMeProvider(ref.watch(authStateProvider).session?.mobile ?? '')).valueOrNull;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T('SarvaMed', size: 20, w: 800),
            T('Admin', size: 13, w: 700, color: kSub),
          ]),
        ),
        const SizedBox(height: 20),
        for (final t in AdminTab.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              button: true,
              selected: t == tab,
              child: GestureDetector(
                onTap: () => onTab(t),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: t == tab ? kBlueTint : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Icon(_adminTabIcons[t.index], size: 20, color: t == tab ? kSapphire : kInk2),
                    const SizedBox(width: 10),
                    T(adminTabLabels[t.index], size: 15, w: t == tab ? 800 : 600, color: t == tab ? kSapphire : kInk2),
                  ]),
                ),
              ),
            ),
          ),
        const Spacer(),
        if (me != null && me.name.isNotEmpty)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: T(me.name, size: 14, w: 700, ellipsis: true)),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: AdminLanguageMenu()),
        Align(alignment: Alignment.centerLeft, child: LinkButton('Sign out', color: kRed, onTap: () => partnerSignOut(ref))),
      ]),
    );
  }
}

/// The language, as a small menu.
class AdminLanguageMenu extends ConsumerWidget {
  const AdminLanguageMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
        tooltip: tr('Language'),
        onSelected: (code) => setLanguage(ref.read(keyValueStoreProvider), code),
        itemBuilder: (_) => [
          for (final l in languages) PopupMenuItem(value: l.$2, child: Text(tr(l.$1))),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.translate_rounded, size: 18, color: kSub),
            const SizedBox(width: 6),
            T(languages.firstWhere((l) => l.$2 == appLang.value, orElse: () => languages.first).$1, size: 14, w: 600, color: kSub),
          ]),
        ),
      );
}

/// The phone's menu in each page's title row: language and sign-out (the
/// website has them in the side menu).
class AdminMenuButton extends ConsumerWidget {
  const AdminMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (MediaQuery.sizeOf(context).width >= kPartnerTwoPaneWidth) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      tooltip: tr('Menu'),
      icon: const Icon(Icons.more_vert_rounded, color: kInk),
      onSelected: (v) {
        if (v == 'out') {
          partnerSignOut(ref);
        } else {
          setLanguage(ref.read(keyValueStoreProvider), v);
        }
      },
      itemBuilder: (_) => [
        for (final l in languages) PopupMenuItem(value: l.$2, child: Text(tr(l.$1))),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'out', child: Text(tr('Sign out'), style: const TextStyle(color: kRed))),
      ],
    );
  }
}
