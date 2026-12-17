import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glass_header.dart' show GlassHeader;
import 'kit.dart' show motionOff;
import 'tokens.dart' show kBg;

/// Dragging the footer's pill: the tab pages lie side by side and slide
/// with it, like swipeable tabs, then settle on the tab let go of.
class TabScrub extends ChangeNotifier {
  TabScrub._();
  static final instance = TabScrub._();

  /// The tab pages in footer order (branch indices).
  List<int> strip = const [];

  /// Where the pill is, in footer tabs; null when nobody is dragging.
  double? pos;

  /// Set once the finger lifts: the tab the pages ease onto.
  int? target;

  bool get active => pos != null;

  void drag(List<int> pages, double p) {
    strip = pages;
    target = null;
    pos = p;
    notifyListeners();
  }

  void settle(int k) {
    if (pos == null) return;
    if (k < 0 || k >= strip.length || motionOff) return clear();
    target = k;
    notifyListeners();
  }

  void clear() {
    pos = null;
    target = null;
    notifyListeners();
  }
}

/// The tab pages, kept alive like an [IndexedStack].
///
/// A tap changes them the way the system tab bar does: the page you leave
/// drifts ~20 pt away and fades out while the new one drifts in from the side
/// you're heading to. Dragging the pill slides whole pages with it instead
/// ([TabScrub]).
class FadingTabs extends StatefulWidget {
  const FadingTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadingTabs> createState() => _FadingTabsState();
}

/// Where one page is right now (tap changes).
class _Look {
  double opacity = 0;
  double dx = 0;
  double toDx = 0;
}

class _FadingTabsState extends State<FadingTabs> with SingleTickerProviderStateMixin {
  static const _shift = 20.0;
  static const _fadeIn = 0.085;
  static const _fadeOut = 0.06;
  static const _move = 0.09;

  /// How quickly the pages settle after a drag (seconds).
  static const _settle = 0.075;

  /// Settled, but the tab switch hasn't arrived yet: since when (s).
  double? _waiting;

  final _scrub = TabScrub.instance;
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;
  final Map<int, _Look> _looks = {};

  @override
  void initState() {
    super.initState();
    _looks[widget.index] = _Look()..opacity = 1;
    _scrub.addListener(_onScrub);
  }

  void _onScrub() {
    if (_scrub.target != null) _run();
    setState(() {});
  }

  void _run() {
    if (_ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  @override
  void didUpdateWidget(FadingTabs old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (motionOff || _scrub.active) {
      // A drag already slid the pages there.
      _looks
        ..clear()
        ..[widget.index] = (_Look()..opacity = 1);
      return;
    }
    final dir = widget.index > old.index ? 1.0 : -1.0;
    for (final e in _looks.entries) {
      if (e.key != widget.index) e.value.toDx = -dir * _shift;
    }
    final next = _looks.putIfAbsent(widget.index, _Look.new);
    if (next.opacity < 0.05) next.dx = dir * _shift;
    next.toDx = 0;
    _run();
  }

  void _tick(Duration now) {
    final dt = _last == null ? 1 / 60 : (now - _last!).inMicroseconds / 1e6;
    _last = now;
    double ease(double from, double to, double tau) => to + (from - to) * math.exp(-dt / tau);
    var moving = false;

    // After a drag: ease the pages onto the tab let go of, and hold them
    // there until that tab is really the open one (the switch lands a frame
    // or more later), so it never plays the tap change on top.
    final t = _scrub.target;
    if (_scrub.pos != null && t != null) {
      final p = ease(_scrub.pos!, t.toDouble(), _settle);
      if ((p - t).abs() >= 0.002) {
        _scrub.pos = p;
        _waiting = null;
        moving = true;
      } else {
        _scrub.pos = t.toDouble();
        final arrived = t < _scrub.strip.length && _scrub.strip[t] == widget.index;
        _waiting = (_waiting ?? 0) + dt;
        if (arrived || _waiting! > 0.8) {
          _waiting = null;
          _looks
            ..clear()
            ..[widget.index] = (_Look()..opacity = 1);
          _scrub.clear();
        } else {
          moving = true;
        }
      }
    }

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
    if (mounted) setState(() {});
    if (!moving) _ticker.stop();
  }

  @override
  void dispose() {
    _scrub.removeListener(_onScrub);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth;
      final scrub = _scrub.pos;
      final strip = _scrub.strip;
      // The native top-bar buttons belong to the open page: slide them with it.
      final k = strip.indexOf(widget.index);
      GlassHeader.instance.slide(scrub == null ? 0 : (k < 0 ? width : (k - scrub) * width));

      // Opacity and sideways offset of page [i]; null: not on screen.
      (double, double)? look(int i) {
        if (scrub != null) {
          final k = strip.indexOf(i);
          if (k < 0) return null;
          final d = k - scrub;
          return d.abs() < 1 ? (1.0, d * width) : null;
        }
        final l = _looks[i];
        if (l != null) return (l.opacity, l.dx);
        return i == widget.index ? (1.0, 0.0) : null;
      }

      Widget page(int i) {
        final current = i == widget.index;
        final l = look(i);
        return Offstage(
          key: ValueKey(i),
          offstage: l == null,
          // Only the open page runs: a neighbour sliding by mustn't take
          // over the native top bar (it goes by TickerMode).
          child: TickerMode(
            enabled: current,
            child: IgnorePointer(
              ignoring: !current || scrub != null,
              // Always the same wrappers, so a page is never re-parented.
              child: Opacity(
                opacity: (l?.$1 ?? 0).clamp(0.0, 1.0),
                child: Transform.translate(offset: Offset(l?.$2 ?? 0, 0), child: widget.children[i]),
              ),
            ),
          ),
        );
      }

      // Hidden pages first, then the ones on their way out, the open one on top.
      final order = [
        for (var i = 0; i < widget.children.length; i++)
          if (i != widget.index) i,
        if (widget.index >= 0 && widget.index < widget.children.length) widget.index,
      ];
      return ColoredBox(
        color: kBg,
        child: Stack(fit: StackFit.expand, children: [for (final i in order) page(i)]),
      );
    });
  }
}
