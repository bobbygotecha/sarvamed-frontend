import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../icons/sm_icon.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';

class SmNavItem {
  const SmNavItem({required this.label, required this.icon, this.outlineWhenIdle = false});

  final String label;

  /// An id from [SmIcons].
  final String icon;

  /// The icon is drawn filled only while its tab is selected.
  final bool outlineWhenIdle;
}

/// Floating bottom bar: 16px from the sides and bottom, 70px high, 24px
/// radius, blurred white. The selected tab is sapphire with a bold label.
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
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(16, inset)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(SmRadius.navBar),
          boxShadow: const [
            BoxShadow(color: Color(0x1F10243E), blurRadius: 32, offset: Offset(0, 12)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(SmRadius.navBar),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: SmSize.navBarHeight,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              color: const Color(0xF0FFFFFF),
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
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.onTap});

  final SmNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SmColors.sapphire : SmColors.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SmIcon(item.icon, size: 22, color: color, outline: item.outlineWhenIdle && !selected),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                style: SmText.small.copyWith(
                  fontSize: 13,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
