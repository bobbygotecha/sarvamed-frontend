import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'kit.dart' show motionOff;
import 'tokens.dart' show kBg;

/// The tab pages, kept alive like an [IndexedStack], changing the way the
/// system tab bar does: the page you leave drifts ~20 pt away and fades out
/// while the new one drifts in from the side you're heading to and fades in.
///
/// Every page eases towards where it should be from wherever it is now, so a
/// change that starts before the last one finished (dragging the pill across
/// the tabs) carries on smoothly instead of jumping.
class FadingTabs extends StatefulWidget {
  const FadingTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadingTabs> createState() => _FadingTabsState();
}

/// Where one page is right now.
class _Look {
  double opacity = 0;
  double dx = 0;
  double toDx = 0;
}

class _FadingTabsState extends State<FadingTabs> with SingleTickerProviderStateMixin {
  static const _shift = 20.0;

  /// Time constants (seconds): how quickly a page reaches where it's going.
  static const _fadeIn = 0.085;
  static const _fadeOut = 0.06;
  static const _move = 0.09;

  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;
  final Map<int, _Look> _looks = {};

  @override
  void initState() {
    super.initState();
    _looks[widget.index] = _Look()..opacity = 1;
  }

  @override
  void didUpdateWidget(FadingTabs old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (motionOff) {
      _looks
        ..clear()
        ..[widget.index] = (_Look()..opacity = 1);
      return;
    }
    final dir = widget.index > old.index ? 1.0 : -1.0;
    // Everything else drifts away from where you're heading.
    for (final e in _looks.entries) {
      if (e.key != widget.index) e.value.toDx = -dir * _shift;
    }
    final next = _looks.putIfAbsent(widget.index, _Look.new);
    if (next.opacity < 0.05) next.dx = dir * _shift; // comes in from that side
    next.toDx = 0;
    if (!_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = _last == null ? 1 / 60 : (now - _last!).inMicroseconds / 1e6;
    _last = now;
    double ease(double from, double to, double tau) => to + (from - to) * math.exp(-dt / tau);
    var moving = false;
    final gone = <int>[];
    for (final e in _looks.entries) {
      final l = e.value;
      final current = e.key == widget.index;
      l.opacity = ease(l.opacity, current ? 1 : 0, current ? _fadeIn : _fadeOut);
      l.dx = ease(l.dx, l.toDx, _move);
      if (current) {
        if ((1 - l.opacity) < 0.004 && l.dx.abs() < 0.2) {
          l.opacity = 1;
          l.dx = 0;
        } else {
          moving = true;
        }
      } else if (l.opacity < 0.004) {
        gone.add(e.key);
      } else {
        moving = true;
      }
    }
    for (final k in gone) {
      _looks.remove(k);
    }
    setState(() {});
    if (!moving) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget page(int i) {
      final current = i == widget.index;
      final look = _looks[i];
      return Offstage(
        key: ValueKey(i),
        offstage: look == null && !current,
        child: TickerMode(
          enabled: current,
          child: IgnorePointer(
            ignoring: !current,
            // Always the same wrappers, so a page is never re-parented.
            child: Opacity(
              opacity: (look?.opacity ?? (current ? 1 : 0)).clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(look?.dx ?? 0, 0), child: widget.children[i]),
            ),
          ),
        ),
      );
    }

    // Hidden pages first, then the ones fading out, then the open one on top.
    final order = [
      for (var i = 0; i < widget.children.length; i++)
        if (i != widget.index && !_looks.containsKey(i)) i,
      for (var i = 0; i < widget.children.length; i++)
        if (i != widget.index && _looks.containsKey(i)) i,
      if (widget.index >= 0 && widget.index < widget.children.length) widget.index,
    ];
    return ColoredBox(
      color: kBg,
      child: Stack(fit: StackFit.expand, children: [for (final i in order) page(i)]),
    );
  }
}
