import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/icons/sm_icon.dart';
import 'kit.dart';

class NavItem {
  const NavItem({required this.label, required this.icon, this.outlineWhenIdle = false});

  final String label;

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

/// The app's footer, after the Claude app: one solid section with the
/// search bar (upload on the left, scan on the right) and the tabs right
/// below it. No blur: the page ends where the footer starts.
class AppFooter extends StatelessWidget {
  const AppFooter({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.onSearch,
    required this.onUpload,
    required this.onScan,
  });

  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onSearch;
  final VoidCallback onUpload;
  final VoidCallback onScan;

  Widget _circle(String label, Widget icon, VoidCallback onTap, {Color bg = Colors.white}) => Semantics(
        button: true,
        label: tr(label),
        excludeSemantics: true,
        child: Tap(
          scale: 0.9,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(shape: BoxShape.circle, color: bg, border: Border.all(color: const Color(0x1A193A65))),
            child: Center(child: icon),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    // Strong frosted glass: the page shows through, heavily blurred.
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40, tileMode: TileMode.mirror),
        child: Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, math.max(8, inset - 10)),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x9EFFFFFF), Color(0xC7F4F7FB)],
        ),
        border: Border(top: BorderSide(color: Color(0xB3FFFFFF))),
        boxShadow: [BoxShadow(color: Color(0x1410243E), blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // The search bar: tap anywhere to search.
        Semantics(
          button: true,
          label: tr('Search medicines'),
          child: Tap(
            scale: 0.99,
            haptic: false,
            onTap: () {
              HapticFeedback.selectionClick();
              onSearch();
            },
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: const Color(0x8CFFFFFF),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xE6FFFFFF)),
                boxShadow: const [BoxShadow(color: Color(0x0F10243E), blurRadius: 10, offset: Offset(0, 2))],
              ),
              child: Row(children: [
                _circle('Upload a prescription', const Icon(Icons.add_rounded, size: 24, color: kInk), onUpload),
                const SizedBox(width: 12),
                const Expanded(child: T('Search medicines', size: 16, color: kSub, ellipsis: true)),
                _circle('Scan a prescription', const Sv('kde6a1d', size: 19, color: kInk), onScan),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 8),
        // The tabs.
        SizedBox(
          height: 54,
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(child: _FooterTab(item: items[i], selected: i == currentIndex, onTap: () => onTap(i))),
          ]),
        ),
      ]),
        ),
      ),
    );
  }
}

class _FooterTab extends StatelessWidget {
  const _FooterTab({required this.item, required this.selected, required this.onTap});

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? kSapphire : kSub;
    return Semantics(
      button: true,
      selected: selected,
      label: tr(item.label),
      excludeSemantics: true,
      child: Tap(
        haptic: false,
        scale: 0.92,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: 58,
            height: 32,
            decoration: BoxDecoration(
              color: selected ? const Color(0x1F193A65) : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Center(child: SmIcon(item.icon, size: 23, color: color, outline: item.outlineWhenIdle && !selected)),
          ),
          const SizedBox(height: 3),
          Flexible(child: T(item.label, size: 11, lh: 1.2, w: selected ? 800 : 600, color: color, ellipsis: true)),
        ]),
      ),
    );
  }
}
