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

/// The glass search bar that floats above the tab bar, after iOS 26's
/// bottom accessory: "Search medicines" with an upload button at the end.
/// On iOS 26 the system draws the real one; this is the same bar for
/// everything else.
class SearchDock extends StatelessWidget {
  const SearchDock({super.key, required this.onSearch, required this.onUpload});

  final VoidCallback onSearch;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Semantics(
          button: true,
          label: tr('Search medicines'),
          child: Tap(
            scale: 0.98,
            onTap: () {
              HapticFeedback.selectionClick();
              onSearch();
            },
            child: _Frosted(
              height: 56,
              padding: const EdgeInsets.only(left: 18, right: 7),
              child: Row(children: [
                const Sv('k0f84d0', size: 20, color: kInk2),
                const SizedBox(width: 10),
                const Expanded(child: T('Search medicines', size: 16, color: kSub, ellipsis: true)),
                Semantics(
                  button: true,
                  label: tr('Upload a prescription'),
                  child: Tap(
                    scale: 0.9,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onUpload();
                    },
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: kSapphire),
                      child: const Center(child: Sv('kde6a1d', size: 19, color: Colors.white)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// The same frosted glass as the tab bar, so the two read as one set.
class _Frosted extends StatelessWidget {
  const _Frosted({required this.child, required this.height, this.padding});

  final Widget child;
  final double height;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(999));
    return DecoratedBox(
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
          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30, tileMode: TileMode.mirror),
          child: Container(
            height: height,
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: const Color(0xCCFFFFFF), width: 1),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xEDFFFFFF), Color(0xDEF6F8FB)],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
