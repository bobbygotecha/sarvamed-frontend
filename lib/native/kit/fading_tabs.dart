import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/icons/sm_icon.dart';
import 'glass_header.dart' show GlassHeader;
import 'kit.dart' show motionOff;
import 'tokens.dart' show kBg, kInk;

/// Dragging the footer's pill, the way the system app does it: the page
/// fades away to a quiet background showing only the icon of the tab under
/// the pill, and the chosen tab's page fades in when the finger lifts.
class TabScrub extends ChangeNotifier {
  TabScrub._();
  static final instance = TabScrub._();

  /// The tab pages in footer order (branch indices), and their icons.
  List<int> strip = const [];
  List<String> icons = const [];

  /// Where the pill is, in footer tabs, while the finger is down.
  double? pos;

  /// Set once the finger lifts: the footer tab to land on (-1: none).
  int? target;

  bool get dragging => pos != null && target == null;
  bool get active => pos != null;

  void drag(List<int> pages, List<String> tabIcons, double p) {
    strip = pages;
    icons = tabIcons;
    target = null;
    pos = p;
    notifyListeners();
  }

  void settle(int k) {
    if (pos == null) return;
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
/// you're heading to. Dragging the pill veils the pages instead ([TabScrub]).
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

  /// How closely the page follows the pill, and how it comes back (seconds).
  static const _follow = 0.035;
  static const _veilOff = 0.09;

  /// The footer tab open when the drag began (-1: none in the footer).
  int? _from;

  /// The open page's drift while the pill is dragged away from it.
  double _drift = 0;

  final _scrub = TabScrub.instance;
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;
  final Map<int, _Look> _looks = {};

  /// 0: the page shows; 1: only the background and the tab's icon.
  double _veil = 0;

  /// Each tab icon's opacity in the veil (footer index → 0..1).
  final Map<int, double> _ghosts = {};

  /// After letting go: how long the switch to the chosen tab has been awaited.
  double? _waiting;

  @override
  void initState() {
    super.initState();
    _looks[widget.index] = _Look()..opacity = 1;
    _scrub.addListener(_run);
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
    if (motionOff || _scrub.active || _veil > 0.01) {
      // Under the veil: the new page simply comes back in when it lifts.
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

  /// The footer tab whose icon the veil shows.
  int? get _hover {
    final p = _scrub.pos;
    if (p == null || _scrub.icons.isEmpty) return null;
    final t = _scrub.target;
    if (t != null) return t >= 0 && t < _scrub.icons.length ? t : null;
    return p.round().clamp(0, _scrub.icons.length - 1);
  }

  void _tick(Duration now) {
    final dt = _last == null ? 1 / 60 : (now - _last!).inMicroseconds / 1e6;
    _last = now;
    double ease(double from, double to, double tau) => to + (from - to) * math.exp(-dt / tau);
    var moving = false;

    final sc = _scrub;
    if (sc.active && _from == null) _from = sc.strip.indexOf(widget.index);
    var veilTo = 0.0, driftTo = 0.0, tau = _veilOff;

    if (sc.dragging) {
      // The open page follows the pill: as it moves away the page slides the
      // other way and fades; back over its own tab, it's all there again.
      final d = (_from ?? -1) < 0 ? 1.0 : sc.pos! - _from!;
      final a = d.abs().clamp(0.0, 1.0);
      veilTo = Curves.easeOut.transform((a / 0.6).clamp(0.0, 1.0));
      driftTo = -d.sign * a * _shift;
      tau = _follow;
    } else if (sc.target != null) {
      // Let go: hold until the chosen tab is the open one, then show it.
      final t = sc.target!;
      final arrived = t < 0 || t >= sc.strip.length || sc.strip[t] == widget.index;
      _waiting = (_waiting ?? 0) + dt;
      if (arrived || _waiting! > 0.8) {
        // A new page comes in from the side the pill went to.
        if (t >= 0 && t != _from && _veil > 0.3) _drift = (t > (_from ?? t) ? 1 : -1) * _shift;
        _waiting = null;
        _from = null;
        sc.pos = null;
        sc.target = null;
      } else {
        veilTo = t == _from ? 0 : 1;
        driftTo = t == _from ? 0 : _drift;
      }
    } else {
      _from = null;
    }

    _veil = ease(_veil, veilTo, tau);
    _drift = ease(_drift, driftTo, sc.dragging ? _follow : _move);
    if ((_veil - veilTo).abs() < 0.004) _veil = veilTo;
    if ((_drift - driftTo).abs() < 0.2) _drift = driftTo;
    if (_veil != veilTo || _drift != driftTo) moving = true;

    // The faint icon of the tab under the pill (not over the page you're on).
    final t = sc.target;
    final hover = sc.dragging ? _hover : (t != null && t >= 0 ? t : null);
    for (var k = 0; k < sc.icons.length; k++) {
      final to = k == hover && k != _from ? 1.0 : 0.0;
      var v = ease(_ghosts[k] ?? 0, to, 0.07);
      if ((v - to).abs() < 0.004) {
        v = to;
      } else {
        moving = true;
      }
      _ghosts[k] = v;
    }
    if (_scrub.active) moving = true;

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
    // The native top-bar buttons go with the page.
    GlassHeader.instance.veil(1 - _veil);
    if (mounted) setState(() {});
    if (!moving) _ticker.stop();
  }

  @override
  void dispose() {
    _scrub.removeListener(_run);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = 1 - _veil;

    Widget page(int i) {
      final current = i == widget.index;
      final l = _looks[i] ?? (current ? (_Look()..opacity = 1) : null);
      return Offstage(
        key: ValueKey(i),
        offstage: l == null,
        child: TickerMode(
          enabled: current,
          child: IgnorePointer(
            ignoring: !current || _scrub.active,
            // Always the same wrappers, so a page is never re-parented.
            child: Opacity(
              opacity: ((l?.opacity ?? 0) * shown).clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset((l?.dx ?? 0) + (current ? _drift : 0), 0), child: widget.children[i]),
            ),
          ),
        ),
      );
    }

    final order = [
      for (var i = 0; i < widget.children.length; i++)
        if (i != widget.index) i,
      if (widget.index >= 0 && widget.index < widget.children.length) widget.index,
    ];
    return ColoredBox(
      color: kBg,
      child: Stack(fit: StackFit.expand, children: [
        // The veil: the tab under the pill, as a quiet icon.
        for (final e in _ghosts.entries)
          if (e.value > 0 && e.key < _scrub.icons.length)
            Center(
              child: Opacity(
                opacity: (e.value * _veil * 0.22).clamp(0.0, 1.0),
                child: SmIcon(_scrub.icons[e.key], size: 56, color: kInk),
              ),
            ),
        for (final i in order) page(i),
      ]),
    );
  }
}
