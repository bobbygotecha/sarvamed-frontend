import 'package:flutter/widgets.dart';

import 'kit.dart' show motionOff;

/// The tab pages, kept alive like an [IndexedStack], with a short crossfade
/// when the open tab changes: the new page fades in over the old one, which
/// stays still underneath so nothing flashes through.
class FadingTabs extends StatefulWidget {
  const FadingTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadingTabs> createState() => _FadingTabsState();
}

class _FadingTabsState extends State<FadingTabs> with SingleTickerProviderStateMixin {
  late final AnimationController _fade =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 200), value: 1)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) setState(() => _previous = null);
        });

  late final Animation<double> _curved = CurvedAnimation(parent: _fade, curve: Curves.easeOut);

  /// The page fading out underneath, while the fade runs.
  int? _previous;

  @override
  void didUpdateWidget(FadingTabs old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (motionOff) {
      _previous = null;
      _fade.value = 1;
      return;
    }
    _previous = old.index;
    _fade.forward(from: 0);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget page(int i) {
      final current = i == widget.index;
      final visible = current || i == _previous;
      return Offstage(
        key: ValueKey(i),
        offstage: !visible,
        child: TickerMode(
          enabled: current,
          child: IgnorePointer(
            ignoring: !current,
            // Always the same wrapper, so a page is never re-parented.
            child: FadeTransition(
              opacity: current && _previous != null ? _curved : kAlwaysCompleteAnimation,
              child: widget.children[i],
            ),
          ),
        ),
      );
    }

    // Order: hidden pages, then the one fading out, then the open one on top.
    final order = [
      for (var i = 0; i < widget.children.length; i++)
        if (i != widget.index && i != _previous) i,
      if (_previous != null && _previous != widget.index) _previous!,
      widget.index,
    ];
    return Stack(fit: StackFit.expand, children: [for (final i in order) page(i)]);
  }
}
