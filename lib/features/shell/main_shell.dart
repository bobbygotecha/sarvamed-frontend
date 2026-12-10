import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/sm_icon.dart';
import '../../core/live_config.dart';
import '../../native/kit/nav_bar.dart';
import '../../native/kit/glass_footer.dart';
import '../../native/nav.dart';
import '../../native/data/family.dart' show meProvider;
import '../../native/kit/search_flight.dart';
import '../../native/kit/sheet.dart' show sheetCover;
import '../../native/registry.dart' show nativeScreens;
import '../../native/screens/easy_mode.dart';
import '../../native/screens/search.dart' show SearchScreen;
import '../../native/screens/swara_sheet.dart' show showSwaraSheet;

/// The five tabs, in order.
const shellTabs = <NavItem>[
  NavItem(label: 'Home', icon: SmIcons.homeFilled, outlineWhenIdle: true, selectedIcon: SmIcons.homeSelected),
  NavItem(label: 'Orders', icon: SmIcons.orders, selectedIcon: SmIcons.ordersFilled),
  NavItem(label: 'Family', icon: SmIcons.family, selectedIcon: SmIcons.familyFilled),
  NavItem(label: 'Records', icon: SmIcons.records, selectedIcon: SmIcons.recordsFilled),
  NavItem(label: 'Account', icon: SmIcons.account, selectedIcon: SmIcons.accountFilled),
];

/// iOS 26 and later draw the footer on Apple's own Liquid Glass (see
/// [GlassFooter]); everything else gets the same layout drawn by the app
/// ([AppFooter]).
final bool useGlassFooter = () {
  if (kIsWeb || !Platform.isIOS || Platform.environment.containsKey('FLUTTER_TEST')) return false;
  // For CI comparisons: the Flutter footer even on iOS 26.
  if (const bool.fromEnvironment('SARVAMED_NO_GLASS')) return false;
  final m = RegExp(r'(\d+)\.\d+').firstMatch(Platform.operatingSystemVersion);
  return (int.tryParse(m?.group(1) ?? '') ?? 0) >= 26;
}();

/// For CI recordings only (`--dart-define=SARVAMED_TAB_TOUR=true`): after
/// the app settles, visit each tab once and come back to Home.
const _tabTour = bool.fromEnvironment('SARVAMED_TAB_TOUR');
bool _tourDone = false;

Future<void> _tour(StatefulNavigationShell shell) async {
  // CI starts recording when it sees this line.
  debugPrint('SARVAMED_TOUR_READY');
  await Future<void>.delayed(const Duration(seconds: 8));
  for (final i in [1, 2, 3, 0]) {
    shell.goBranch(i);
    debugPrint('SARVAMED_TOUR_TAB $i');
    await Future<void>.delayed(const Duration(milliseconds: 1600));
  }
  // Then the search bar's flight up into the search page, and back.
  _tourSearch?.call();
  await Future<void>.delayed(const Duration(milliseconds: 3200));
  _tourClose?.call();
}

VoidCallback? _tourSearch;
VoidCallback? _tourClose;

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
    if (_tabTour && !_tourDone) {
      _tourDone = true;
      _tour(navigationShell);
    }
    final live = ref.watch(liveConfigProvider);
    // Account isn't in the footer (it opens from the avatar on Home), and
    // Family and Records leave it while they're switched off.
    final shown = [
      for (var i = 0; i < shellTabs.length; i++)
        if (_tabScreens[i] != 'Account' && live.allows(_tabScreens[i])) i
    ];
    final branch = navigationShell.currentIndex;
    if (_tabScreens[branch] != 'Account' && !shown.contains(branch)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => navigationShell.goBranch(0));
    }
    // -1 on Account: no tab is lit.
    final selected = shown.indexOf(branch);
    final items = [for (final i in shown) shellTabs[i]];
    void tap(int k) => _go(shown[k]);
    final s = _searchFor(_tabScreens[branch], live);
    final size = MediaQuery.sizeOf(context);
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    // The search bar flies up into the search page.
    void search() => !live.allows(s.to)
        ? go(context, s.to)
        : flyToSearch(
          context,
          from: useGlassFooter ? GlassFooter.searchRect(size, inset) : AppFooter.searchRect(size, inset),
          hint: s.hint,
          name: s.to,
          page: s.to == 'Search' ? (_) => const SearchScreen(initial: '') : nativeScreens[s.to]!,
        );
    void scan() => go(context, s.scanTo);
    if (_tabTour) {
      _tourSearch = search;
      _tourClose = () {
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.of(context, rootNavigator: true).maybePop();
      };
    }
    final showScan = live.allows(s.scanTo);
    // Swara takes the last place in the tab row while she's live.
    final onSwara = live.on(Feature.swara)
        ? () => showSwaraSheet(context, firstName: ref.read(meProvider).valueOrNull?.name.split(' ').first ?? '')
        : null;
    Widget drawn() => AppFooter(
          items: items,
          currentIndex: selected,
          onTap: tap,
          onSearch: search,
          onScan: scan,
          hint: s.hint,
          scanLabel: s.scanLabel,
          showScan: showScan,
          onSwara: onSwara,
        );
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: useGlassFooter
          // The page blur behind a sheet cannot reach the native footer, so
          // while a sheet is open the app's own drawing of the same footer
          // stands in for it and blurs with the page; the native one stays
          // in place, hidden, keeping its size and state.
          ? ValueListenableBuilder<double>(
              valueListenable: sheetCover,
              builder: (_, cover, glass) {
                if (cover <= 0) return glass!;
                return Stack(clipBehavior: Clip.none, children: [
                  Visibility(visible: false, maintainSize: true, maintainAnimation: true, maintainState: true, child: glass!),
                  Positioned(left: 0, right: 0, bottom: 0, child: drawn()),
                ]);
              },
              child: GlassFooter(
                // A different set of tabs needs a new native view.
                key: ValueKey('${shown.join()}${onSwara != null}'),
                items: items,
                currentIndex: selected,
                onTap: tap,
                onSearch: search,
                onScan: scan,
                hint: s.hint,
                scanLabel: s.scanLabel,
                showScan: showScan,
                onSwara: onSwara,
              ),
            )
          : drawn(),
    );
  }
}

/// The screen behind each tab, in [shellTabs] order.
const _tabScreens = ['Home', 'Orders', 'FamilyHub', 'Records', 'Account'];

/// What the footer's search bar does on each tab: Orders searches orders,
/// Records searches records (and its upload button adds a report); the
/// other tabs search medicines. The button at the end opens the upload
/// screen (camera, photos or a file), not the camera straight away.
({String hint, String to, String scanLabel, String scanTo}) _searchFor(String tab, LiveConfig live) => switch (tab) {
      'Orders' => (hint: 'Search orders', to: 'OrderSearch', scanLabel: 'Upload a prescription', scanTo: 'RxUpload'),
      'Records' => (
          hint: 'Search records',
          to: 'RecordSearch',
          scanLabel: live.on(Feature.recordsUpload) ? 'Upload a report' : 'Upload a prescription',
          scanTo: 'RxUpload',
        ),
      _ => (hint: 'Search medicines', to: 'Search', scanLabel: 'Upload a prescription', scanTo: 'RxUpload'),
    };
