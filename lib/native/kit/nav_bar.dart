import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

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

/// Floating bottom bar: 16px from the sides and bottom, 70px high, 24px
/// radius, frosted white. The selected tab is sapphire with a bold label.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.items, required this.currentIndex, required this.onTap});

  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    final radius = BorderRadius.circular(24);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(16, inset)),
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: radius, boxShadow: const [BoxShadow(color: Color(0x1F10243E), blurRadius: 32, offset: Offset(0, 12))]),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: 70,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              color: const Color(0xF0FFFFFF),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(child: _NavButton(item: items[i], selected: i == currentIndex, onTap: () => onTap(i))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? kSapphire : kMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: Tap(
        haptic: false,
        scale: 0.92,
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: SmIcon(item.icon, size: 22, color: color, outline: item.outlineWhenIdle && !selected),
              ),
              const SizedBox(height: 4),
              Flexible(child: T(item.label, size: 13, lh: 1.2, w: selected ? 800 : 600, color: color, ellipsis: true)),
            ],
          ),
        ),
      ),
    );
  }
}
