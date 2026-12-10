import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/icons/sm_icon.dart';
import 'kit.dart';
import 'swara.dart' show SwaraAvatar;

class NavItem {
  const NavItem({required this.label, required this.icon, this.outlineWhenIdle = false, this.selectedIcon});

  final String label;

  /// Drawn instead of [icon] while the tab is selected (a filled icon).
  final String? selectedIcon;

  /// An id from [SmIcons].
  final String icon;

  /// The icon is drawn filled only while its tab is selected.
  final bool outlineWhenIdle;
}

/// The floating "liquid glass" tab bar, after iOS 26: a frosted capsule that
/// lets the page show through, with a glass bubble behind the selected tab.
///
/// * Tapping a tab sends the bubble there on a spring; it stretches while it
///   travels and settles with a little give.
/// * Dragging along the bar carries the bubble under the finger, clicking at
///   each tab, and selects where the finger lets go.
class FloatingNavBar extends StatefulWidget {
  const FloatingNavBar({super.key, required this.items, required this.currentIndex, required this.onTap});

  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  State<FloatingNavBar> createState() => _FloatingNavBarState();
}

class _FloatingNavBarState extends State<FloatingNavBar> with SingleTickerProviderStateMixin {
  /// The bubble's position in tab units (0 = first tab).
  late final AnimationController _x = AnimationController.unbounded(vsync: this, value: widget.currentIndex.toDouble());
  bool _dragging = false;
  int _hover = -1;

  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 30);

  @override
  void didUpdateWidget(FloatingNavBar old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex && !_dragging) _glideTo(widget.currentIndex);
  }

  void _glideTo(int i) {
    if (motionOff) {
      _x.value = i.toDouble();
      return;
    }
    _x.animateWith(SpringSimulation(_spring, _x.value, i.toDouble(), _x.velocity));
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  double _slot(double width) => (width - 12) / widget.items.length;

  void _dragTo(double dx, double width) {
    final pos = ((dx - 6) / _slot(width) - 0.5).clamp(0.0, widget.items.length - 1.0);
    _x.value = pos;
    final i = pos.round();
    if (i != _hover) {
      _hover = i;
      HapticFeedback.selectionClick();
    }
    setState(() {});
  }

  void _release() {
    final i = _x.value.round().clamp(0, widget.items.length - 1);
    setState(() {
      _dragging = false;
      _hover = -1;
    });
    _glideTo(i);
    if (i != widget.currentIndex) widget.onTap(i);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    const radius = BorderRadius.all(Radius.circular(34));
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(12, inset - 6)),
      child: LayoutBuilder(builder: (context, c) {
        final width = c.maxWidth;
        final slot = _slot(width);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) {
            setState(() => _dragging = true);
            _x.stop();
            _dragTo(d.localPosition.dx, width);
          },
          onHorizontalDragUpdate: (d) => _dragTo(d.localPosition.dx, width),
          onHorizontalDragEnd: (_) => _release(),
          onHorizontalDragCancel: _release,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(color: Color(0x1A10243E), blurRadius: 30, offset: Offset(0, 12)),
                BoxShadow(color: Color(0x0D10243E), blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                // A plain, strong blur: frosted like iOS, with no blocky
                // artefacts over pictures. The milky tint below keeps the
                // labels readable over dark banners as well as light pages.
                filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.mirror),
                child: Container(
                  height: 68,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: const Color(0xCCFFFFFF), width: 1),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xE6FFFFFF), Color(0xD1F6F8FB)],
                    ),
                  ),
                  child: Stack(children: [
                    // The glass bubble behind the selected tab.
                    AnimatedBuilder(
                      animation: _x,
                      builder: (_, __) {
                        final speed = _x.velocity.abs();
                        final stretch = _dragging ? 1.08 : 1 + math.min(speed * 0.06, 0.32);
                        final w = slot * stretch;
                        return Positioned(
                          left: _x.value * slot - (w - slot) / 2,
                          top: 0,
                          bottom: 0,
                          width: w,
                          child: AnimatedScale(
                            scale: _dragging ? 1.06 : 1,
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            child: const _Bubble(),
                          ),
                        );
                      },
                    ),
                    Row(children: [
                      for (var i = 0; i < widget.items.length; i++)
                        Expanded(
                          child: AnimatedBuilder(
                            animation: _x,
                            builder: (_, __) {
                              // How "selected" this tab looks: follows the bubble.
                              final near = (1 - (_x.value - i).abs()).clamp(0.0, 1.0);
                              return _NavButton(
                                item: widget.items[i],
                                glow: _dragging || _x.isAnimating ? near : (i == widget.currentIndex ? 1 : 0),
                                selected: i == widget.currentIndex,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  _glideTo(i);
                                  widget.onTap(i);
                                },
                              );
                            },
                          ),
                        ),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: const Color(0x14193A65),
          border: Border.all(color: const Color(0x0F193A65), width: 1),
        ),
      );
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.glow, required this.selected, required this.onTap});

  final NavItem item;
  final double glow;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(kSub, kSapphire, glow)!;
    return Semantics(
      button: true,
      selected: selected,
      label: tr(item.label),
      excludeSemantics: true,
      child: Tap(
        haptic: false,
        scale: 0.9,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.scale(
              scale: 1 + glow * 0.06,
              child: SmIcon(item.icon, size: 23, color: color, outline: item.outlineWhenIdle && glow < 0.5),
            ),
            const SizedBox(height: 3),
            Flexible(child: T(item.label, size: 11, lh: 1.2, w: glow > 0.5 ? 800 : 600, color: color, ellipsis: true)),
          ],
        ),
      ),
    );
  }
}

/// The footer on phones without iOS 26's Liquid Glass: the same layout as
/// [GlassFooter], drawn by the app. A glass search bar (search icon, a
/// centred hint, scan at the end) and, below it, the tab icons with no bar
/// around them; the open tab sits in a navy pill that slides across.
class AppFooter extends StatelessWidget {
  const AppFooter({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.onSearch,
    required this.onScan,
    this.hint = 'Search medicines',
    this.scanLabel = 'Upload a prescription',
    this.showScan = true,
    this.onSwara,
  });

  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onSearch;
  final VoidCallback onScan;

  /// What the search bar searches on this tab ("Search orders").
  final String hint;
  final String scanLabel;
  final bool showScan;

  /// Opens Swara; her face sits at the end of the tab row when set.
  final VoidCallback? onSwara;

  /// Where the search bar is on screen, for the flight into the search page.
  static Rect searchRect(Size screen, double bottomInset) {
    final height = 22 + 58 + 12 + 52 + math.max(6.0, bottomInset - 12);
    return Rect.fromLTWH(16, screen.height - height + 22, screen.width - 32, 58);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return FloatingFooter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 22, 16, math.max(6, inset - 12)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _SearchBar(onSearch: onSearch, onScan: onScan, hint: hint, scanLabel: scanLabel, showScan: showScan),
          const SizedBox(height: 12),
          _IconTabs(items: items, currentIndex: currentIndex, onTap: onTap, onSwara: onSwara),
        ]),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onSearch, required this.onScan, required this.hint, required this.scanLabel, required this.showScan});

  final VoidCallback onSearch;
  final VoidCallback onScan;
  final String hint;
  final String scanLabel;
  final bool showScan;

  @override
  Widget build(BuildContext context) => Container(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(29),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xF7FFFFFF), Color(0xEBF8FAFD)],
          ),
          border: Border.all(color: const Color(0xE6FFFFFF)),
          boxShadow: const [
            BoxShadow(color: Color(0x1A10243E), blurRadius: 28, offset: Offset(0, 10)),
            BoxShadow(color: Color(0x0D10243E), blurRadius: 4, offset: Offset(0, 1)),
          ],
        ),
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: tr(hint),
              excludeSemantics: true,
              child: Tap(
                scale: 0.99,
                haptic: false,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSearch();
                },
                child: Row(children: [
                  const SizedBox(width: 20),
                  const Icon(Icons.search_rounded, size: 25, color: kInk2),
                  const SizedBox(width: 8),
                  // Each tab searches its own things; the words cross-fade.
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: T(hint, key: ValueKey(hint), size: 17, w: 500, color: kMuted, align: TextAlign.center, ellipsis: true),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          if (!showScan) const SizedBox(width: 60),
          if (showScan) Semantics(
            button: true,
            label: tr(scanLabel),
            excludeSemantics: true,
            child: Tap(
              scale: 0.88,
              onTap: () {
                HapticFeedback.selectionClick();
                onScan();
              },
              child: const SizedBox(width: 60, height: 58, child: Center(child: Icon(Icons.document_scanner_outlined, size: 24, color: kInk2))),
            ),
          ),
        ]),
      );
}

class _IconTabs extends StatelessWidget {
  const _IconTabs({required this.items, required this.currentIndex, required this.onTap, this.onSwara});

  final List<NavItem> items;

  /// The open tab; -1 when the screen isn't one of them (Account).
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback? onSwara;

  static const _pill = 72.0;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth / (items.length + (onSwara == null ? 0 : 1));
          return Stack(children: [
            // The navy pill behind the open tab, sliding across with a bounce.
            if (currentIndex >= 0)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              left: (w * currentIndex + (w - _pill) / 2).clamp(0.0, c.maxWidth - _pill),
              top: 2,
              bottom: 2,
              width: _pill,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNavyMid, kNavy]),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                  boxShadow: const [BoxShadow(color: Color(0x2E10243E), blurRadius: 12, offset: Offset(0, 5))],
                ),
              ),
            ),
            Row(children: [
              for (var i = 0; i < items.length; i++)
                SizedBox(width: w, child: _IconTab(item: items[i], selected: i == currentIndex, onTap: () => onTap(i))),
              if (onSwara != null)
                SizedBox(
                  width: w,
                  child: Semantics(
                    button: true,
                    label: tr('Ask Swara'),
                    excludeSemantics: true,
                    child: Tap(scale: 0.88, onTap: onSwara!, child: const Center(child: SwaraAvatar(size: 34, online: true))),
                  ),
                ),
            ]),
          ]);
        }),
      );
}

/// The pop of a tab icon as it becomes the open one.
final _pop = TweenSequence<double>([
  TweenSequenceItem(tween: Tween(begin: 0.82, end: 1.16).chain(CurveTween(curve: Curves.easeOut)), weight: 45),
  TweenSequenceItem(tween: Tween(begin: 1.16, end: 1.0).chain(CurveTween(curve: Curves.easeInOutBack)), weight: 55),
]);

class _IconTab extends StatelessWidget {
  const _IconTab({required this.item, required this.selected, required this.onTap});

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: tr(item.label),
        excludeSemantics: true,
        child: Tap(
          haptic: false,
          scale: 0.9,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              reverseDuration: const Duration(milliseconds: 160),
              // The newly open tab's icon pops (a dip, a spring past full
              // size, settle) as it fades from outline to filled.
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: CurvedAnimation(parent: anim, curve: const Interval(0, 0.5)),
                child: (child.key == const ValueKey(true))
                    ? ScaleTransition(scale: anim.drive(_pop), child: child)
                    : child,
              ),
              child: SmIcon(
                selected ? (item.selectedIcon ?? item.icon) : item.icon,
                key: ValueKey(selected),
                size: 26,
                color: selected ? Colors.white : kInk2,
                outline: item.outlineWhenIdle && !selected,
              ),
            ),
          ),
        ),
      );
}
