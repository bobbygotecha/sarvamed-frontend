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
      body: _TabFade(index: navigationShell.currentIndex, child: navigationShell),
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

/// The new tab fades and rises in a few points when the tab changes.
class _TabFade extends StatefulWidget {
  const _TabFade({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<_TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<_TabFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);

  @override
  void didUpdateWidget(_TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final t = Curves.easeOutCubic.transform(_c.value);
          return Opacity(opacity: 0.4 + 0.6 * t, child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child));
        },
      );
}
