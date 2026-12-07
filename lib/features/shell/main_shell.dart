import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/sm_icon.dart';
import '../../native/kit/nav_bar.dart';
import '../../native/nav.dart';
import '../../native/screens/easy_mode.dart';

/// The five tabs, in order.
const shellTabs = <NavItem>[
  NavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true, selectedIcon: SmIcons.homeSelected),
  NavItem(label: 'Orders', icon: SmIcons.orders, selectedIcon: SmIcons.ordersFilled),
  NavItem(label: 'Family', icon: SmIcons.family, selectedIcon: SmIcons.familyFilled),
  NavItem(label: 'Records', icon: SmIcons.records, selectedIcon: SmIcons.recordsFilled),
  NavItem(label: 'Account', icon: SmIcons.account, selectedIcon: SmIcons.accountFilled),
];

/// Five tabs under one footer: the search bar with the tabs below it.
/// Each tab keeps its own scroll position.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _go(int i) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Easy mode replaces the whole app with one simple screen.
    if (ref.watch(easyModeProvider) != null) return const EasyModeScreen();
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: AppFooter(
        items: shellTabs,
        currentIndex: navigationShell.currentIndex,
        onTap: _go,
        onSearch: () => go(context, 'Search'),
        onUpload: () => go(context, 'RxUpload'),
        onScan: () => go(context, 'RxCamera'),
      ),
    );
  }
}
