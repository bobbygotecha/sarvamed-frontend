import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/icons/sm_icon.dart';
import '../native/kit/fading_tabs.dart';
import '../native/kit/footer_search.dart';
import '../native/kit/glass_footer.dart';
import '../native/kit/glass_header.dart';
import '../native/kit/kit.dart';
import '../native/kit/nav_bar.dart';
import '../native/kit/search_flight.dart';
import 'partner_layout.dart';

/// The Partner app's frame, the customer app's own: pages with a large
/// title under a frosted status bar, and the footer (the glass search bar
/// with the tab icons under it, the open tab in a navy pill that can be
/// dragged) with the tabs fading from one to the next. On iOS 26 the
/// footer and the title buttons are Apple's Liquid Glass, as in the
/// customer app; elsewhere the app draws the same.
///
/// On a wide screen (the counter PC, the SarvaMed team's website) the tabs
/// are a side menu instead.

/// The tab icons of the Partner app (ids for [SmIcon] and [NavItem]).
abstract final class PartnerIcons {
  static const orders = SmIcons.orders;
  static const ordersFilled = SmIcons.ordersFilled;
  static const history = 'p_history';
  static const store = 'p_store';
  static const deliveries = 'p_deliveries';
  static const today = 'p_today';
  static const dashboard = 'p_dashboard';
  static const riders = 'p_riders';
}

const _icons = {
  PartnerIcons.history:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 12a8.5 8.5 0 1 0 2.6-6.1L3.5 8.5"/><path d="M3.5 3.5v5h5"/><path d="M12 7.5V12l3 2"/></svg>',
  PartnerIcons.store:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M3 9l1.6-5h14.8L21 9"/><path d="M3 9h18v1.5a3 3 0 0 1-6 0a3 3 0 0 1-6 0a3 3 0 0 1-6 0z"/><path d="M5 13.2V20h14v-6.8"/><path d="M10 20v-4h4v4"/></svg>',
  PartnerIcons.deliveries:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M21 8l-9-5-9 5v8l9 5 9-5z"/><path d="M3 8l9 5 9-5"/><path d="M12 13v8"/><path d="M7.5 5.5l9 5"/></svg>',
  PartnerIcons.today:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="5" width="18" height="16" rx="3"/><path d="M3 10h18M8 3v4M16 3v4"/><path d="M8.5 15l2.2 2.2 4.8-4.4"/></svg>',
  PartnerIcons.dashboard:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="8" height="8" rx="2"/><rect x="13" y="3" width="8" height="5" rx="2"/><rect x="13" y="10" width="8" height="11" rx="2"/><rect x="3" y="13" width="8" height="8" rx="2"/></svg>',
  PartnerIcons.riders:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><circle cx="5.5" cy="17" r="3"/><circle cx="18.5" cy="17" r="3"/><path d="M5.5 17l4-8h5l4 8"/><path d="M10 9H7"/><path d="M14.5 9l1-3h2.5"/></svg>',
};

/// Adds the Partner app's tab icons to [SmIcon] (once; cheap to repeat).
void registerPartnerIcons() {
  if (SmIcon.extra.containsKey(PartnerIcons.history)) return;
  SmIcon.extra.addAll(_icons);
}

/// One tab of the shell: its footer icon and spoken name, and its page.
class PartnerTab {
  const PartnerTab({required this.label, required this.icon, this.selectedIcon, required this.builder});
  final String label;
  final String icon;
  final String? selectedIcon;
  final WidgetBuilder builder;

  NavItem get item => NavItem(label: label, icon: icon, selectedIcon: selectedIcon);
}

/// What the footer's search bar searches on a role's screens.
class PartnerSearch {
  const PartnerSearch({required this.hint, required this.page});
  final String hint;
  final WidgetBuilder page;
}

/// Space the footer takes over the end of a page (as the customer tabs
/// keep with `NScreen(extraBottom: 96)`); 0 outside the shell and on wide
/// screens, where there is no footer.
class PartnerShellScope extends InheritedWidget {
  const PartnerShellScope({super.key, required this.footer, required super.child});
  final double footer;

  static double footerOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PartnerShellScope>()?.footer ?? 0;

  @override
  bool updateShouldNotify(PartnerShellScope old) => old.footer != footer;
}

/// The footer's share of a tab page's end: what the customer tab pages keep.
const kPartnerFooterSpace = 96.0;

/// The tabs of one role under the customer app's footer (on a phone) or
/// beside a side menu (wide screens). Each tab keeps its place; a tab's
/// page is built the first time it opens.
class PartnerShell extends StatefulWidget {
  const PartnerShell({
    super.key,
    required this.tabs,
    required this.index,
    required this.onTab,
    this.search,
    this.title = 'SarvaMed',
    this.role = '',
    this.menuFooter,
  });

  final List<PartnerTab> tabs;
  final int index;
  final ValueChanged<int> onTab;

  /// The footer's search bar; without it the footer is the glass tab bar
  /// alone.
  final PartnerSearch? search;

  /// The side menu's heading on wide screens ("SarvaMed", "Pharmacy").
  final String title;
  final String role;

  /// Under the side menu's tabs: who is signed in, language, sign-out.
  final Widget? menuFooter;

  @override
  State<PartnerShell> createState() => _PartnerShellState();
}

class _PartnerShellState extends State<PartnerShell> {
  /// Tabs opened so far (their pages stay alive).
  late final Set<int> _built = {widget.index};

  @override
  void initState() {
    super.initState();
    registerPartnerIcons();
  }

  void _go(int i) {
    HapticFeedback.selectionClick();
    if (i != widget.index) widget.onTab(i);
  }

  void _search(BuildContext context) {
    final s = widget.search;
    if (s == null) return;
    if (partnerTwoPane(context)) {
      Navigator.of(context).push(CupertinoPageRoute<void>(builder: s.page));
      return;
    }
    if (glassHeaderOn) {
      FooterSearch.instance.open(s.page);
      return;
    }
    final size = MediaQuery.sizeOf(context);
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    flyToSearch(context, from: AppFooter.searchRect(size, inset), hint: s.hint, name: 'PartnerSearch', page: s.page);
  }

  @override
  Widget build(BuildContext context) {
    _built.add(widget.index);
    final wide = partnerTwoPane(context);
    final pages = FadingTabs(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.tabs.length; i++)
          _built.contains(i) ? Builder(builder: widget.tabs[i].builder) : const SizedBox.shrink(),
      ],
    );
    if (wide) {
      return Scaffold(
        backgroundColor: kBg,
        body: SafeArea(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 248,
              child: _SideMenu(
                title: widget.title,
                role: widget.role,
                tabs: widget.tabs,
                index: widget.index,
                onTab: _go,
                search: widget.search,
                onSearch: () => _search(context),
                footer: widget.menuFooter,
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1, color: kBorder),
            Expanded(child: PartnerShellScope(footer: 0, child: pages)),
          ]),
        ),
      );
    }
    final items = [for (final t in widget.tabs) t.item];
    final search = widget.search;
    final Widget footer;
    if (search == null) {
      footer = FloatingFooter(child: Padding(padding: const EdgeInsets.only(top: 18), child: FloatingNavBar(items: items, currentIndex: widget.index, onTap: _go)));
    } else if (glassHeaderOn) {
      footer = GlassFooter(
        key: ValueKey(widget.tabs.length),
        items: items,
        currentIndex: widget.index,
        onTap: _go,
        onSearch: () => _search(context),
        onScan: () {},
        hint: search.hint,
        showScan: false,
        // Dragging the pill veils the pages; the chosen tab fades in on release.
        onDrag: (p) => TabScrub.instance.drag([for (var i = 0; i < items.length; i++) i], [for (final t in items) t.icon], p),
        onDragEnd: (k) {
          TabScrub.instance.settle(k);
          if (k >= 0 && k < items.length && k != widget.index) widget.onTab(k);
        },
      );
    } else {
      footer = AppFooter(
        items: items,
        currentIndex: widget.index,
        onTap: _go,
        onSearch: () => _search(context),
        onScan: () {},
        hint: search.hint,
        showScan: false,
      );
    }
    return Scaffold(
      backgroundColor: kBg,
      extendBody: true,
      body: PartnerShellScope(
        footer: kPartnerFooterSpace,
        child: glassHeaderOn && search != null ? Stack(children: [pages, const Positioned.fill(child: FooterSearchLayer())]) : pages,
      ),
      bottomNavigationBar: footer,
    );
  }
}

/// The wide screens' side menu: the tabs, search, and what [footer] holds.
class _SideMenu extends StatelessWidget {
  const _SideMenu({
    required this.title,
    required this.role,
    required this.tabs,
    required this.index,
    required this.onTab,
    required this.search,
    required this.onSearch,
    required this.footer,
  });
  final String title;
  final String role;
  final List<PartnerTab> tabs;
  final int index;
  final ValueChanged<int> onTab;
  final PartnerSearch? search;
  final VoidCallback onSearch;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(title, size: 22, w: 800, ls: -0.02),
                if (role.isNotEmpty) T(role, size: 13, w: 700, color: kSub),
              ]),
            ),
            const SizedBox(height: 18),
            if (search != null) ...[
              Tap(
                scale: 0.98,
                label: search!.hint,
                onTap: onSearch,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(22), border: Border.all(color: kBorder)),
                  child: Row(children: [
                    const Icon(Icons.search_rounded, size: 20, color: kInk2),
                    const SizedBox(width: 8),
                    Expanded(child: T(search!.hint, size: 14, w: 500, color: kMuted, ellipsis: true)),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
            ],
            for (var i = 0; i < tabs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Semantics(
                  button: true,
                  selected: i == index,
                  label: tr(tabs[i].label),
                  excludeSemantics: true,
                  child: Tap(
                    scale: 0.98,
                    haptic: false,
                    onTap: () => onTab(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: i == index
                            ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyMid, kNavy])
                            : null,
                      ),
                      child: Row(children: [
                        SmIcon(i == index ? (tabs[i].selectedIcon ?? tabs[i].icon) : tabs[i].icon, size: 22, color: i == index ? Colors.white : kInk2),
                        const SizedBox(width: 12),
                        Expanded(child: T(tabs[i].label, size: 15, w: i == index ? 800 : 600, color: i == index ? Colors.white : kInk2)),
                      ]),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            if (footer != null) footer!,
          ]),
        ),
      );
}

/// A tab page's large title, as the customer tabs have it ("Orders", 28,
/// with a line under it), with round glass buttons at the end. Use it as the
/// first sliver: `box(PartnerTitle(...), t: 22)`.
class PartnerTitle extends StatelessWidget {
  const PartnerTitle(this.title, {super.key, this.sub, this.actions = const []});
  final String title;
  final String? sub;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(title, size: 28, w: 800, ls: -0.025),
            if (sub != null) ...[
              const SizedBox(height: 2),
              T(sub!, size: 14, color: kSub),
            ],
          ]),
        ),
        for (final a in actions) ...[const SizedBox(width: 10), a],
      ]);
}

/// A round Liquid Glass button for a page's title row (the customer
/// Orders page's filter button): on iOS 26 Apple's own glass in the top bar.
class PartnerHeaderButton extends StatelessWidget {
  const PartnerHeaderButton({
    super.key,
    required this.id,
    required this.icon,
    required this.symbol,
    required this.label,
    required this.onTap,
    this.badge = false,
    this.tint,
  });

  /// Stays the same for the same button, so the glass bar can morph it.
  final String id;
  final IconData icon;

  /// The SF Symbol drawn by the glass bar on iOS 26.
  final String symbol;
  final String label;
  final VoidCallback onTap;
  final bool badge;

  /// Filled (sapphire glass, white icon), as the active filter button is.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    if (glassHeaderHere(context)) {
      return GlassHeaderItems.at(HeaderButton(id: id, symbol: symbol, label: tr(label), badge: badge, onTap: onTap));
    }
    return Tap(
      scale: 0.92,
      label: label,
      onTap: onTap,
      child: Stack(clipBehavior: Clip.none, children: [
        LiquidGlass(
          width: 44,
          height: 44,
          shape: BoxShape.circle,
          tint: tint,
          child: Icon(icon, size: 21, color: tint == null ? kInk : Colors.white),
        ),
        if (badge)
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: kOrange, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
            ),
          ),
      ]),
    );
  }
}

/// Height of [PartnerPage]'s title row, under the status bar.
const kPartnerTitleBar = 64.0;

/// A tab page whose body is a page of its own: an [NScreen] with no header
/// (the rider's Deliveries and Today). The large title and its round glass
/// buttons sit over the top of the body, and the body gets their height in
/// `MediaQuery.paddingOf(context).top`, so it starts below them and its
/// frosted top edge covers them as it scrolls, as the customer's tab pages
/// do under the status bar. The body keeps the footer clear itself
/// (`NScreen(extraBottom: 96)`).
class PartnerPage extends StatelessWidget {
  const PartnerPage({super.key, required this.title, this.actions = const [], required this.body});
  final String title;
  final List<Widget> actions;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Stack(children: [
      Positioned.fill(
        child: MediaQuery(
          data: mq.copyWith(
            padding: mq.padding.copyWith(top: mq.padding.top + kPartnerTitleBar),
            viewPadding: mq.viewPadding.copyWith(top: mq.viewPadding.top + kPartnerTitleBar),
          ),
          child: body,
        ),
      ),
      Positioned(
        top: mq.padding.top,
        left: 0,
        right: 0,
        height: kPartnerTitleBar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(children: [
            Expanded(child: T(title, size: 28, w: 800, ls: -0.025, ellipsis: true)),
            for (final a in actions) ...[const SizedBox(width: 10), a],
          ]),
        ),
      ),
    ]);
  }
}
