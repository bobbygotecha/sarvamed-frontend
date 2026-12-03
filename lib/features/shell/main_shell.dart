import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uikit_tab_bar/uikit_tab_bar.dart';

import '../../core/icons/sm_icon.dart';
import '../../core/i18n.dart';
import '../../native/kit/nav_bar.dart';
import '../../native/kit/tokens.dart';
import '../../native/screens/easy_mode.dart';

/// The five tabs, in order.
const shellTabs = <NavItem>[
  NavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true),
  NavItem(label: 'Orders', icon: SmIcons.orders),
  NavItem(label: 'Family', icon: SmIcons.family),
  NavItem(label: 'Records', icon: SmIcons.records),
  NavItem(label: 'Account', icon: SmIcons.account),
];

/// The app's own line icons for the native bar, in the order of
/// [shellTabs]: outlined when idle, with a soft fill when selected (template
/// images, so iOS tints them). Drawn from the same paths as the app's icons.
const _tabIcons = ['home', 'orders', 'family', 'records', 'account'];

/// iOS 26 and later get Apple's own Liquid Glass tab bar: the real
/// UITabBarController, with the system lens that follows the finger.
/// Everything else gets the app's own floating bar.
final bool useNativeTabBar = () {
  if (kIsWeb || !Platform.isIOS || Platform.environment.containsKey('FLUTTER_TEST')) return false;
  final m = RegExp(r'(\d+)\.\d+').firstMatch(Platform.operatingSystemVersion);
  return (int.tryParse(m?.group(1) ?? '') ?? 0) >= 26;
}();

/// Five tabs with a floating bar. Each tab keeps its own scroll position.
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
    if (useNativeTabBar) {
      return UIKitTabScaffold(
        tabBar: UIKitTabBar(
          tabs: [
            for (final (i, t) in shellTabs.indexed)
              UIKitTab(
                id: '$i',
                label: tr(t.label),
                icon: UIKitTabIcon.image(
                  AssetImage('assets/tabs/${_tabIcons[i]}${i == navigationShell.currentIndex ? '_on' : ''}.png'),
                  size: const Size(25, 25),
                ),
              ),
          ],
          selectedId: '${navigationShell.currentIndex}',
          onSelected: (id) => _go(int.parse(id)),
          onReselect: (id) => _go(int.parse(id)),
          // Off: UIKit would count drags inside sheets too.
          minimizeBehavior: UIKitTabBarMinimizeBehavior.never,
          style: const UIKitTabBarStyle(
            tintColor: kSapphire,
            selectedColor: kSapphire,
            unselectedColor: kSub,
            titleFontAsset: 'assets/fonts/PlusJakartaSans-700.ttf',
            titleFontSize: 10.5,
            brightness: Brightness.light,
          ),
        ),
        body: _TabFade(index: navigationShell.currentIndex, child: navigationShell),
      );
    }
    return Scaffold(
      extendBody: true,
      body: _TabFade(index: navigationShell.currentIndex, child: navigationShell),
      bottomNavigationBar: FloatingNavBar(
        items: shellTabs,
        currentIndex: navigationShell.currentIndex,
        onTap: _go,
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
