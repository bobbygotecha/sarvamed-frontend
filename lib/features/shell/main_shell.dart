import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/sm_icon.dart';
import '../../native/kit/nav_bar.dart';

/// The five tabs, in order.
const shellTabs = <NavItem>[
  NavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true),
  NavItem(label: 'Orders', icon: SmIcons.orders),
  NavItem(label: 'Family', icon: SmIcons.family),
  NavItem(label: 'Records', icon: SmIcons.records),
  NavItem(label: 'Account', icon: SmIcons.account),
];

/// Five tabs with a floating bar. Each tab keeps its own scroll position.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: FloatingNavBar(
        items: shellTabs,
        currentIndex: navigationShell.currentIndex,
        onTap: (i) {
          HapticFeedback.selectionClick();
          navigationShell.goBranch(
            i,
            initialLocation: i == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}
