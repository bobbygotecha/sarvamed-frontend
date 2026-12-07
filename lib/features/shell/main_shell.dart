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

/// The app's own line icons for the native bar, in the order of
/// [shellTabs]: outlined when idle, with a soft fill when selected (template
/// images, so iOS tints them). Drawn from the same paths as the app's icons.
const _tabIcons = ['home', 'orders', 'family', 'records', 'account'];

/// iOS 26 and later get Apple's own Liquid Glass tab bar: the real
/// UITabBarController, with the system lens that follows the finger.
/// It floats over the page with the search bar above it (the bar's bottom
/// accessory). Everything else gets the app's own two glass capsules.
final bool useNativeTabBar = () {
  if (kIsWeb || !Platform.isIOS || Platform.environment.containsKey('FLUTTER_TEST')) return false;
  final m = RegExp(r'(\d+)\.\d+').firstMatch(Platform.operatingSystemVersion);
  return (int.tryParse(m?.group(1) ?? '') ?? 0) >= 26;
}();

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
          // Search, upload and scan float above the tabs in Apple's glass,
          // like iOS 26's own apps.
          accessory: UIKitTabAccessory(
            title: tr('Search medicines'),
            icon: const UIKitTabIcon.symbol('magnifyingglass'),
            actions: [
              UIKitAccessoryAction(id: 'upload', icon: const UIKitTabIcon.symbol('plus'), semanticLabel: tr('Upload a prescription')),
              UIKitAccessoryAction(
                  id: 'scan', icon: const UIKitTabIcon.symbol('doc.viewfinder'), semanticLabel: tr('Scan a prescription')),
            ],
            onTap: () => go(context, 'Search'),
            onAction: (id) => go(context, id == 'scan' ? 'RxCamera' : 'RxUpload'),
          ),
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
        body: navigationShell,
      );
    }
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
