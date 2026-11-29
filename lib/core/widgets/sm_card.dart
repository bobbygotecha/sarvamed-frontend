import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// White card with the soft card shadow. 20px radius, 16px padding.
class SmCard extends StatelessWidget {
  const SmCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(SmSpace.cardPadding),
    this.onTap,
    this.color = SmColors.surface,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(SmRadius.card),
        boxShadow: SmShadows.card,
        border: border,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}
