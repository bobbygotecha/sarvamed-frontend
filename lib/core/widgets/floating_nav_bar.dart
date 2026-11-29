import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';

class SmNavItem {
  const SmNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Floating bottom bar: 70px high, 24px radius, blurred white. The active
/// tab shows a filled icon, sapphire colour and a bold label.
class SmFloatingNavBar extends StatelessWidget {
  const SmFloatingNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<SmNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: SmSpace.s12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SmSpace.s16),
        child: Container(
          height: SmSize.navBarHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SmRadius.navBar),
            boxShadow: SmShadows.raised,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(SmRadius.navBar),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(224),
                  borderRadius: BorderRadius.circular(SmRadius.navBar),
                  border: Border.all(color: Colors.white.withAlpha(180)),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _NavButton(
                          item: items[i],
                          selected: i == currentIndex,
                          onTap: () => onTap(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final SmNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SmColors.sapphire : SmColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: SmMotion.toggle,
              child: Icon(
                selected ? item.activeIcon : item.icon,
                key: ValueKey<bool>(selected),
                size: 24,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.label,
              style: SmText.small.copyWith(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
