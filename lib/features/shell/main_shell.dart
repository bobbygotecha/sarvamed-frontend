import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/sm_icon.dart';
import '../../core/widgets/floating_nav_bar.dart';

const _items = <SmNavItem>[
  SmNavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true),
  SmNavItem(label: 'Orders', icon: SmIcons.orders),
  SmNavItem(label: 'Family', icon: SmIcons.family),
  SmNavItem(label: 'Records', icon: SmIcons.records),
  SmNavItem(label: 'Account', icon: SmIcons.account),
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
