import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/floating_nav_bar.dart';

const _items = <SmNavItem>[
  SmNavItem(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
  SmNavItem(
      label: 'Orders', icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded),
  SmNavItem(label: 'Family', icon: Icons.people_outline, activeIcon: Icons.people_rounded),
  SmNavItem(label: 'Records', icon: Icons.folder_outlined, activeIcon: Icons.folder_rounded),
  SmNavItem(label: 'Account', icon: Icons.person_outline, activeIcon: Icons.person_rounded),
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
      bottomNavigationBar: SmFloatingNavBar(
        items: _items,
        currentIndex: navigationShell.currentIndex,
        onTap: (i) => navigationShell.goBranch(
          i,
          initialLocation: i == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
