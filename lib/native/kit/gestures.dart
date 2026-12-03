import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// One row of a [Peek] menu.
class PeekAction {
  const PeekAction(this.label, this.icon, this.onTap, {this.destructive = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;
}

/// Long-press preview: the card lifts out of the page with a menu of quick
/// actions under it, like iOS context menus. A normal tap still opens it.
class Peek extends StatelessWidget {
  const Peek({super.key, required this.child, required this.actions, this.radius = 20});
  final Widget child;
  final List<PeekAction> actions;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return child;
    return CupertinoContextMenu.builder(
      enableHapticFeedback: true,
      actions: [
        for (final a in actions)
          CupertinoContextMenuAction(
            isDestructiveAction: a.destructive,
            trailingIcon: a.icon,
            onPressed: () {
              Navigator.of(context, rootNavigator: true).pop();
              a.onTap();
            },
            child: Text(tr(a.label)),
          ),
      ],
      builder: (context, animation) {
        // Lift: the shadow grows as the card rises.
        final lift = CupertinoContextMenu.animationOpensAt;
        final v = animation.value < lift ? animation.value / lift : 1.0;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: v == 0 ? null : [BoxShadow(color: kInk.withValues(alpha: 0.18 * v), blurRadius: 30 * v, offset: Offset(0, 12 * v))],
          ),
          child: Material(type: MaterialType.transparency, child: child),
        );
      },
    );
  }
}

/// Swipe left to reveal a red action; past the threshold it clicks and,
/// on release, runs [onSwipe]. [confirm] can ask first (return false to keep).
class Swipe extends StatelessWidget {
  const Swipe({
    super.key,
    required this.id,
    required this.child,
    required this.onSwipe,
    this.label = 'Delete',
    this.icon = CupertinoIcons.delete,
    this.color = kRed,
    this.radius = 20,
    this.confirm,
  });

  final Object id;
  final Widget child;
  final VoidCallback onSwipe;
  final String label;
  final IconData icon;
  final Color color;
  final double radius;
  final Future<bool> Function()? confirm;

  @override
  Widget build(BuildContext context) {
    var armed = false;
    return Dismissible(
      key: ValueKey(id),
      direction: DismissDirection.endToStart,
      dismissThresholds: const {DismissDirection.endToStart: 0.35},
      onUpdate: (d) {
        if (d.reached != armed) {
          armed = d.reached;
          HapticFeedback.selectionClick();
        }
      },
      confirmDismiss: (_) async => confirm == null ? true : await confirm!(),
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        onSwipe();
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 6),
          T(label, size: 15, w: 700, color: Colors.white),
        ]),
      ),
      child: child,
    );
  }
}

/// A shimmering placeholder block for content that is still loading.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8, this.circle = false});
  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final x = -1.5 + 3 * _c.value;
          return Container(
            width: widget.circle ? widget.height : widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: widget.circle ? null : BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment(x - 1, 0),
                end: Alignment(x + 1, 0),
                colors: const [kMist, kPaper, kMist],
                stops: const [0.25, 0.5, 0.75],
              ),
            ),
          );
        },
      );
}

/// A card-shaped placeholder: icon tile, two lines, and a trailing pill.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.lines = 2});
  final int lines;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: cardShadow),
        child: Row(children: [
          const Skeleton(width: 44, height: 44, radius: 12),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const FractionallySizedBox(widthFactor: 0.7, child: Skeleton(height: 14)),
              for (var i = 1; i < lines; i++) ...[
                const SizedBox(height: 10),
                FractionallySizedBox(widthFactor: i.isOdd ? 0.45 : 0.6, child: const Skeleton(height: 11)),
              ],
            ]),
          ),
          const SizedBox(width: 12),
          const Skeleton(width: 56, height: 26, radius: 999),
        ]),
      );
}
