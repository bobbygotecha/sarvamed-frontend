import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart' show languages, setLanguage;
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../../native/kit/kit.dart';
import '../partner_help.dart';
import '../partner_layout.dart';
import '../partner_providers.dart';
import '../partner_shell.dart';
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
    void go(AdminTab t) => ref.read(adminTabProvider.notifier).state = t;
    Widget page(Widget p) => _AdminFrame(child: p);
    return PartnerShell(
      title: 'SarvaMed',
      role: 'Admin',
      index: tab.index,
      onTab: (i) => go(AdminTab.values[i]),
      menuFooter: const _MenuFooter(),
      tabs: [
        PartnerTab(label: adminTabLabels[0], icon: PartnerIcons.dashboard, builder: (_) => page(const AdminTodayPage())),
        PartnerTab(
            label: adminTabLabels[1], icon: PartnerIcons.orders, selectedIcon: PartnerIcons.ordersFilled, builder: (_) => page(const AdminOrdersPage())),
        PartnerTab(label: adminTabLabels[2], icon: PartnerIcons.store, builder: (_) => page(const AdminStoresPage())),
        PartnerTab(label: adminTabLabels[3], icon: PartnerIcons.riders, builder: (_) => page(const AdminRidersPage())),
      ],
    );
  }
}

/// An admin page in the shell: below the status bar, and clear of the
/// footer on a phone.
class _AdminFrame extends StatelessWidget {
  const _AdminFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final footer = PartnerShellScope.footerOf(context);
    return ColoredBox(
      color: kBg,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: footer > 0 ? footer + MediaQuery.paddingOf(context).bottom : 0),
          child: child,
        ),
      ),
    );
  }
}

/// Under the website's side menu: who is signed in, language and sign-out.
class _MenuFooter extends ConsumerWidget {
  const _MenuFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(partnerMeProvider(ref.watch(authStateProvider).session?.mobile ?? '')).valueOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (me != null && me.name.isNotEmpty)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: T(me.name, size: 14, w: 700, ellipsis: true)),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: AdminLanguageMenu()),
      Align(alignment: Alignment.centerLeft, child: LinkButton('Contact SarvaMed', size: 14, onTap: () => showPartnerHelp(context, ref))),
      Align(alignment: Alignment.centerLeft, child: LinkButton('Sign out', color: kRed, onTap: () => partnerSignOut(ref))),
    ]);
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

/// The phone's menu in each page's title row: a round glass button that
/// opens a sheet with the language and sign-out (the website has them in
/// the side menu).
class AdminMenuButton extends ConsumerWidget {
  const AdminMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (MediaQuery.sizeOf(context).width >= kPartnerTwoPaneWidth) return const SizedBox.shrink();
    return Tooltip(
      message: tr('Menu'),
      child: PartnerHeaderButton(
        id: 'admin-menu',
        icon: Icons.more_horiz_rounded,
        symbol: 'ellipsis',
        label: 'Menu',
        onTap: () => showAppSheet<void>(
          context,
          title: 'Menu',
          builder: (c, sc) => SheetList(controller: sc, padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            NGroup(title: 'LANGUAGE', inset: 16, [
              for (final l in languages)
                NRow(
                  title: l.$1,
                  trailing: appLang.value == l.$2 ? const Icon(Icons.check_rounded, color: kSapphire, size: 22) : null,
                  onTap: () {
                    Navigator.of(c).pop();
                    setLanguage(ref.read(keyValueStoreProvider), l.$2);
                  },
                ),
            ]),
            const SizedBox(height: 20),
            NGroup([
              NRow(
                title: 'Contact SarvaMed',
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.support_agent_rounded, size: 20, color: kSapphire),
                ),
                chevron: true,
                onTap: () {
                  Navigator.of(c).pop();
                  showPartnerHelp(context, ref);
                },
              ),
              NRow(
                title: 'Sign out',
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: kRedTint, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.logout_rounded, size: 20, color: kRed),
                ),
                onTap: () {
                  Navigator.of(c).pop();
                  partnerSignOut(ref);
                },
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
