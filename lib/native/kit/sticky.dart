import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'kit.dart';

/// Keeps the top of a page in reach while it scrolls, as Zomato does: once
/// [anchor] (the search row, or the big title) slides up under the status
/// bar, a frosted bar holding [bar] takes its place at the top, and goes
/// again when it scrolls back down.
///
/// Wrap the page's [NScreen] in it; it listens to the page's scrolling.
class StickyTop extends StatefulWidget {
  const StickyTop({super.key, required this.anchor, required this.bar, required this.child, this.dark = true});

  /// The widget in the page that the bar stands in for.
  final GlobalKey anchor;

  /// What the pinned bar shows, under the status bar.
  final Widget bar;
  final Widget child;

  /// Navy glass (pages with a dark top) or light glass.
  final bool dark;

  @override
  State<StickyTop> createState() => _StickyTopState();
}

class _StickyTopState extends State<StickyTop> {
  bool _on = false;

  bool _check(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final box = widget.anchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return false;
    final y = box.localToGlobal(Offset.zero).dy;
    final on = y < MediaQuery.paddingOf(context).top + 8;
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
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: !_on,
            child: AnimatedSlide(
              offset: _on ? Offset.zero : const Offset(0, -0.25),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: _on ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(0, top + 6, 0, 10),
                      decoration: BoxDecoration(
                        color: widget.dark ? const Color(0xEB0B1A2E) : const Color(0xE0F2F4F8),
                        border: Border(bottom: BorderSide(color: widget.dark ? kWhite10 : kLine)),
                      ),
                      // text fields in the bar need a Material above them
                      child: Material(type: MaterialType.transparency, child: widget.bar),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The pinned bar for a page whose big title scrolls away: the title,
/// centred and small, with the page's action on the right.
class StickyTitle extends StatelessWidget {
  const StickyTitle(this.title, {super.key, this.dark = true, this.trailing});
  final String title;
  final bool dark;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: Stack(alignment: Alignment.center, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 72),
            child: T(title, size: 17, w: 800, color: dark ? Colors.white : kInk, ellipsis: true),
          ),
          if (trailing != null) Positioned(right: 20, child: trailing!),
        ]),
      );
}
