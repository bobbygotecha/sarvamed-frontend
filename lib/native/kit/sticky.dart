import 'package:flutter/material.dart';

import 'kit.dart';

/// A search field that sticks to the top as the page scrolls, as Zomato's
/// does: it moves up with the page until it reaches the status bar, then
/// stays there while everything else carries on under it.
///
/// [bar] is the same search row as the one in the page ([anchor]). Once that
/// row reaches the top, this copy takes over at exactly the same spot, on
/// the same navy, so nothing moves, fades or changes colour.
class StickyTop extends StatefulWidget {
  const StickyTop({super.key, required this.anchor, required this.bar, required this.child, this.color = kNavyDeep});

  /// The search row in the page.
  final GlobalKey anchor;

  /// The same row, pinned.
  final Widget bar;
  final Widget child;

  /// What shows behind the pinned row (the page top's own colour).
  final Color color;

  @override
  State<StickyTop> createState() => _StickyTopState();
}

class _StickyTopState extends State<StickyTop> {
  static const _gap = 8.0;
  bool _on = false;
  double _h = 52;

  bool _check(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final box = widget.anchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return false;
    _h = box.size.height;
    final on = box.localToGlobal(Offset.zero).dy <= MediaQuery.paddingOf(context).top + _gap;
    if (on != _on) setState(() => _on = on);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return NotificationListener<ScrollNotification>(
      onNotification: _check,
      child: Stack(children: [
        widget.child,
        if (_on)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: widget.color,
              padding: EdgeInsets.only(top: top + _gap, bottom: 12),
              // text fields in the bar need a Material above them
              child: Material(type: MaterialType.transparency, child: SizedBox(height: _h, child: widget.bar)),
            ),
          ),
      ]),
    );
  }
}
