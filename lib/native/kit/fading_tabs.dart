import 'package:flutter/widgets.dart';

import 'kit.dart' show motionOff;
import 'tokens.dart' show kBg;

/// The tab pages, kept alive like an [IndexedStack], with the system's tab
/// change: the page you leave drifts ~20 pt away and fades out while the new
/// one drifts in from the side you're heading to and fades in, overlapping
/// only briefly so the two are never mixed on screen. Dragging the pill
/// across the tabs switches pages instantly instead ([instantNext]).
class FadingTabs extends StatefulWidget {
  const FadingTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  /// Set just before a tab change that should not animate (dragging the
  /// pill across the tabs); used up by that change.
  static bool instantNext = false;

  @override
  State<FadingTabs> createState() => _FadingTabsState();
}

class _FadingTabsState extends State<FadingTabs> with SingleTickerProviderStateMixin {
  static const _shift = 20.0;

  late final AnimationController _t =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 340), value: 1)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) setState(() => _previous = null);
        });

  /// The page being left, while the change runs.
  int? _previous;

  /// 1 when the new tab is to the right of the old one, -1 to the left.
  double _dir = 1;

  @override
  void didUpdateWidget(FadingTabs old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    final instant = FadingTabs.instantNext;
    FadingTabs.instantNext = false;
    if (motionOff || instant) {
      _previous = null;
      _t.value = 1;
      return;
    }
    _previous = old.index;
    _dir = widget.index > old.index ? 1 : -1;
    _t.forward(from: 0);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  /// Opacity and sideways offset for page [i] right now.
  (double, double) _look(int i) {
    if (_previous == null) return (1, 0);
    final t = _t.value;
    if (i == _previous) {
      // Out in the first half.
      final p = Curves.easeIn.transform((t / 0.5).clamp(0.0, 1.0));
      return (1 - p, -_dir * _shift * Curves.easeOut.transform((t / 0.6).clamp(0.0, 1.0)));
    }
    if (i == widget.index) {
      // In from a third of the way, overlapping the end of the fade-out.
      final p = ((t - 0.35) / 0.65).clamp(0.0, 1.0);
      return (Curves.easeOut.transform(p), _dir * _shift * (1 - Curves.easeOutCubic.transform(p)));
    }
    return (1, 0);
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
            // Always the same wrappers, so a page is never re-parented.
            child: AnimatedBuilder(
              animation: _t,
              child: widget.children[i],
              builder: (_, child) {
                final (o, dx) = _look(i);
                return Opacity(
                  opacity: o,
                  child: Transform.translate(offset: Offset(dx, 0), child: child),
                );
              },
            ),
          ),
        ),
      );
    }

    // Hidden pages first, then the one being left, then the open one on top.
    final order = [
      for (var i = 0; i < widget.children.length; i++)
        if (i != widget.index && i != _previous) i,
      if (_previous != null && _previous != widget.index) _previous!,
      if (widget.index >= 0 && widget.index < widget.children.length) widget.index,
    ];
    // The app's background shows in the moment between the two pages.
    return ColoredBox(
      color: kBg,
      child: Stack(fit: StackFit.expand, children: [for (final i in order) page(i)]),
    );
  }
}
