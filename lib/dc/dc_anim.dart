import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'keyframes_data.dart';

/// Runs the CSS `animation` of a node (transform and opacity only) with the
/// design's own @keyframes. Off under `flutter test`, where an endless ticker
/// would stop screens from settling, so tests and screenshots see the base state.
bool get dcAnimationsOn => !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

class _Tx {
  const _Tx({this.tx = 0, this.ty = 0, this.txp = 0, this.typ = 0, this.rot = 0, this.sx = 1, this.sy = 1});

  final double tx, ty, txp, typ, rot, sx, sy;

  static _Tx lerp(_Tx a, _Tx b, double t) {
    double l(double x, double y) => x + (y - x) * t;
    return _Tx(
      tx: l(a.tx, b.tx),
      ty: l(a.ty, b.ty),
      txp: l(a.txp, b.txp),
      typ: l(a.typ, b.typ),
      rot: l(a.rot, b.rot),
      sx: l(a.sx, b.sx),
      sy: l(a.sy, b.sy),
    );
  }

  static _Tx parse(String? s) {
    if (s == null || s.trim() == 'none') return const _Tx();
    var tx = 0.0, ty = 0.0, txp = 0.0, typ = 0.0, rot = 0.0, sx = 1.0, sy = 1.0;
    for (final m in RegExp(r'(\w+)\(([^)]*)\)').allMatches(s)) {
      final args = m.group(2)!.split(',').map((e) => e.trim()).toList();
      void len(String a, void Function(double px, double pct) f) {
        if (a.endsWith('%')) {
          f(0, (double.tryParse(a.substring(0, a.length - 1)) ?? 0) / 100);
        } else {
          f(double.tryParse(a.replaceAll('px', '')) ?? 0, 0);
        }
      }

      double deg(String a) => (double.tryParse(a.replaceAll('deg', '')) ?? 0) * math.pi / 180;
      switch (m.group(1)) {
        case 'translate':
          len(args[0], (p, q) {
            tx += p;
            txp += q;
          });
          if (args.length > 1) {
            len(args[1], (p, q) {
              ty += p;
              typ += q;
            });
          }
        case 'translateX':
          len(args[0], (p, q) {
            tx += p;
            txp += q;
          });
        case 'translateY':
          len(args[0], (p, q) {
            ty += p;
            typ += q;
          });
        case 'rotate':
          rot += deg(args[0]);
        case 'scale':
          final a = double.tryParse(args[0]) ?? 1;
          sx *= a;
          sy *= args.length > 1 ? (double.tryParse(args[1]) ?? 1) : a;
        case 'scaleX':
          sx *= double.tryParse(args[0]) ?? 1;
        case 'scaleY':
          sy *= double.tryParse(args[0]) ?? 1;
      }
    }
    return _Tx(tx: tx, ty: ty, txp: txp, typ: typ, rot: rot, sx: sx, sy: sy);
  }
}

class _Stop {
  _Stop(this.at, this.tx, this.opacity);
  final double at;
  final _Tx tx;
  final double opacity;
}

class _Kf {
  _Kf(this.stops, this.usesTx, this.usesOpacity);
  final List<_Stop> stops;
  final bool usesTx;
  final bool usesOpacity;
}

Map<String, _Kf>? _all;

Map<String, _Kf> _keyframes() {
  if (_all != null) return _all!;
  final out = <String, _Kf>{};
  final css = kKeyframesCss;
  for (final m in RegExp(r'@keyframes\s+(\w+)\s*\{').allMatches(css)) {
    var i = m.end;
    var d = 1;
    final start = i;
    while (d > 0 && i < css.length) {
      if (css[i] == '{') d++;
      if (css[i] == '}') d--;
      i++;
    }
    final body = css.substring(start, i - 1);
    final stops = <_Stop>[];
    var usesTx = false;
    var usesOp = false;
    for (final b in RegExp(r'([^{}]+)\{([^{}]*)\}').allMatches(body)) {
      final props = <String, String>{};
      for (final decl in b.group(2)!.split(';')) {
        final k = decl.indexOf(':');
        if (k > 0) props[decl.substring(0, k).trim()] = decl.substring(k + 1).trim();
      }
      if (props.containsKey('transform')) usesTx = true;
      if (props.containsKey('opacity')) usesOp = true;
      for (final sel in b.group(1)!.split(',')) {
        final s = sel.trim();
        final at = s == 'from' ? 0.0 : s == 'to' ? 1.0 : (double.tryParse(s.replaceAll('%', '')) ?? 0) / 100;
        stops.add(_Stop(at, _Tx.parse(props['transform']), double.tryParse(props['opacity'] ?? '') ?? double.nan));
      }
    }
    stops.sort((a, b) => a.at.compareTo(b.at));
    if (stops.isEmpty || (!usesTx && !usesOp)) continue;
    // fill in opacity gaps with the previous value (or 1)
    var last = 1.0;
    final fixed = <_Stop>[];
    for (final s in stops) {
      final o = s.opacity.isNaN ? last : s.opacity;
      last = o;
      fixed.add(_Stop(s.at, s.tx, o));
    }
    if (fixed.first.at > 0) fixed.insert(0, _Stop(0, const _Tx(), 1));
    if (fixed.last.at < 1) fixed.add(_Stop(1, const _Tx(), 1));
    out[m.group(1)!] = _Kf(fixed, usesTx, usesOp);
  }
  return _all = out;
}

double _cubic(double x1, double y1, double x2, double y2, double x) {
  double bez(double a, double b, double t) => 3 * a * (1 - t) * (1 - t) * t + 3 * b * (1 - t) * t * t + t * t * t;
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 24; i++) {
    final mid = (lo + hi) / 2;
    if (bez(x1, x2, mid) < x) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return bez(y1, y2, (lo + hi) / 2);
}

double _ease(String fn, double x) {
  fn = fn.trim();
  if (fn == 'linear') return x;
  if (fn == 'ease-in') return _cubic(.42, 0, 1, 1, x);
  if (fn == 'ease-out') return _cubic(0, 0, .58, 1, x);
  if (fn == 'ease-in-out') return _cubic(.42, 0, .58, 1, x);
  if (fn.startsWith('cubic-bezier')) {
    final v = RegExp(r'-?[\d.]+').allMatches(fn).map((e) => double.parse(e.group(0)!)).toList();
    if (v.length == 4) return _cubic(v[0], v[1], v[2], v[3], x);
  }
  if (fn.startsWith('steps')) {
    final n = int.tryParse(RegExp(r'\d+').firstMatch(fn)?.group(0) ?? '1') ?? 1;
    final start = fn.contains('start');
    return start ? ((x * n).ceil() / n).clamp(0.0, 1.0) : ((x * n).floor() / n).clamp(0.0, 1.0);
  }
  return _cubic(.25, .1, .25, 1, x); // ease
}

double _secs(String s) => s.endsWith('ms') ? (double.tryParse(s.replaceAll('ms', '')) ?? 0) / 1000 : (double.tryParse(s.replaceAll('s', '')) ?? 0);

/// Parsed `animation` shorthand.
class DcAnimSpec {
  DcAnimSpec(this.kf, this.dur, this.delay, this.timing, this.iterations, this.alternate, this.fillFwd, this.fillBack);

  final _Kf kf;
  final double dur;
  final double delay;
  final String timing;
  final double iterations;
  final bool alternate;
  final bool fillFwd;
  final bool fillBack;

  static DcAnimSpec? parse(Map<String, String> css) {
    final raw = css['animation'];
    if (raw == null || raw == 'none') return null;
    // split on spaces outside parentheses
    final tokens = <String>[];
    var depth = 0;
    var cur = StringBuffer();
    for (final ch in raw.split('')) {
      if (ch == '(') depth++;
      if (ch == ')') depth--;
      if (ch == ' ' && depth == 0) {
        if (cur.isNotEmpty) tokens.add(cur.toString());
        cur = StringBuffer();
      } else {
        cur.write(ch);
      }
    }
    if (cur.isNotEmpty) tokens.add(cur.toString());
    final kfs = _keyframes();
    String? name;
    final times = <double>[];
    var timing = 'ease';
    var iterations = 1.0;
    var alternate = false;
    var fillFwd = false;
    var fillBack = false;
    for (final t in tokens) {
      if (kfs.containsKey(t)) {
        name = t;
      } else if (RegExp(r'^[\d.]+m?s$').hasMatch(t)) {
        times.add(_secs(t));
      } else if (t == 'infinite') {
        iterations = double.infinity;
      } else if (RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) {
        iterations = double.parse(t);
      } else if (t == 'alternate' || t == 'alternate-reverse') {
        alternate = true;
      } else if (t == 'both') {
        fillFwd = fillBack = true;
      } else if (t == 'forwards') {
        fillFwd = true;
      } else if (t == 'backwards') {
        fillBack = true;
      } else if (t.startsWith('cubic-bezier') || t.startsWith('steps') || const {'ease', 'ease-in', 'ease-out', 'ease-in-out', 'linear'}.contains(t)) {
        timing = t;
      }
    }
    if (name == null || times.isEmpty || times.first <= 0) return null;
    final delayLong = css['animation-delay'];
    final delay = delayLong != null ? _secs(delayLong.trim()) : (times.length > 1 ? times[1] : 0.0);
    return DcAnimSpec(kfs[name]!, times.first, delay, timing, iterations, alternate, fillFwd, fillBack);
  }

  /// State at [elapsed] seconds: (transform, opacity), or null for "no effect".
  (_Tx, double)? at(double elapsed) {
    var t = elapsed - delay;
    double progress;
    if (t < 0) {
      if (!fillBack) return null;
      progress = 0;
    } else {
      final iter = t / dur;
      if (iter >= iterations) {
        if (!fillFwd) return null;
        final last = iterations.floor() - (iterations == iterations.floor() ? 1 : 0);
        final frac = iterations == iterations.floor() ? 1.0 : iterations - iterations.floor();
        progress = alternate && last.isOdd ? 1 - frac : frac;
      } else {
        final n = iter.floor();
        final frac = iter - n;
        progress = alternate && n.isOdd ? 1 - frac : frac;
      }
    }
    final s = kf.stops;
    var i = 0;
    while (i < s.length - 2 && progress >= s[i + 1].at) {
      i++;
    }
    final a = s[i], b = s[i + 1];
    final span = b.at - a.at;
    final local = span <= 0 ? 1.0 : ((progress - a.at) / span).clamp(0.0, 1.0);
    final e = _ease(timing, local);
    return (_Tx.lerp(a.tx, b.tx, e), a.opacity + (b.opacity - a.opacity) * e);
  }

  bool finishedAt(double elapsed) => iterations.isFinite && (elapsed - delay) / dur >= iterations;
}

/// Wraps [child] and plays [spec] on it.
class DcAnim extends StatefulWidget {
  const DcAnim({super.key, required this.spec, required this.origin, required this.child, this.runId});

  final DcAnimSpec spec;

  /// Identifies one run of this animation on one element. If the widget is
  /// rebuilt from scratch mid-run, it carries on instead of starting over.
  final String? runId;
  final Alignment origin;
  final Widget child;

  @override
  State<DcAnim> createState() => _DcAnimState();
}

class _DcAnimState extends State<DcAnim> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _t = ValueNotifier(0);

  static final Stopwatch _clock = Stopwatch()..start();
  static final Map<String, double> _started = {};

  double _offset = 0;

  @override
  void initState() {
    super.initState();
    final id = widget.runId;
    if (id != null) {
      final now = _clock.elapsedMicroseconds / 1e6;
      if (_started.length > 400) _started.removeWhere((_, v) => now - v > 120);
      final at = _started[id];
      if (at != null && now - at < 120) {
        _offset = now - at;
      } else {
        _started[id] = now;
      }
    }
    _t.value = _offset;
    _ticker = createTicker((d) {
      _t.value = _offset + d.inMicroseconds / 1e6;
      if (widget.spec.finishedAt(_t.value) && widget.spec.fillFwd) _ticker.stop();
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    return ValueListenableBuilder<double>(
      valueListenable: _t,
      child: widget.child,
      builder: (context, t, child) {
        final st = spec.at(t);
        if (st == null) {
          // before a delayed start without backwards fill, or after the end
          // without forwards fill: the element's own style applies
          return spec.kf.usesOpacity && t - spec.delay < 0 && !spec.fillBack ? child! : child!;
        }
        final (tx, op) = st;
        Widget w = child!;
        if (spec.kf.usesTx) {
          final m = Matrix4.identity()
            ..translateByDouble(tx.tx, tx.ty, 0, 1)
            ..rotateZ(tx.rot)
            ..scaleByDouble(tx.sx, tx.sy, 1, 1);
          w = Transform(transform: m, alignment: widget.origin, child: w);
          if (tx.txp != 0 || tx.typ != 0) {
            w = FractionalTranslation(translation: Offset(tx.txp, tx.typ), child: w);
          }
        }
        if (spec.kf.usesOpacity && op < 0.999) {
          w = Opacity(opacity: op.clamp(0.0, 1.0).toDouble(), child: w);
        }
        return w;
      },
    );
  }
}

/// `transform-origin` as an Alignment (default centre).
Alignment dcOriginOf(String? raw) {
  if (raw == null) return Alignment.center;
  final t = raw.trim().split(RegExp(r'\s+'));
  double axis(String s, bool horizontal) {
    switch (s) {
      case 'left':
        return -1;
      case 'right':
        return 1;
      case 'top':
        return -1;
      case 'bottom':
        return 1;
      case 'center':
        return 0;
    }
    if (s.endsWith('%')) return (double.tryParse(s.substring(0, s.length - 1)) ?? 50) / 50 - 1;
    return 0;
  }

  final x = t.isNotEmpty ? axis(t[0], true) : 0.0;
  final y = t.length > 1 ? axis(t[1], false) : 0.0;
  return Alignment(x, y);
}

/// CSS motion path (`offset-path: path('M… L…')`): the element's centre rides
/// along the path, from its start, over the `animation` that drives
/// `offset-distance` (an element at left 0 / top 0 centred by negative margins).
class DcMotion extends StatefulWidget {
  const DcMotion({super.key, required this.points, required this.seconds, required this.timing, required this.child});

  final List<Offset> points;
  final double seconds;
  final String timing;
  final Widget child;

  static DcMotion? parse(Map<String, String> css, Widget child) {
    final raw = css['offset-path'];
    if (raw == null) return null;
    final m = RegExp(r"path\(\s*'([^']*)'\s*\)").firstMatch(raw);
    if (m == null) return null;
    final nums = RegExp(r'[ML]\s*(-?[\d.]+)[ ,]+(-?[\d.]+)').allMatches(m.group(1)!);
    final pts = [for (final p in nums) Offset(double.parse(p.group(1)!), double.parse(p.group(2)!))];
    if (pts.length < 2) return null;
    var secs = 0.0;
    var timing = 'ease';
    final anim = css['animation'] ?? '';
    final d = RegExp(r'([\d.]+m?s)').firstMatch(anim);
    if (d != null && dcAnimationsOn) secs = _secs(d.group(1)!);
    final t = RegExp(r'(cubic-bezier\([^)]*\)|ease-in-out|ease-in|ease-out|linear)').firstMatch(anim);
    if (t != null) timing = t.group(1)!;
    return DcMotion(points: pts, seconds: secs, timing: timing, child: child);
  }

  @override
  State<DcMotion> createState() => _DcMotionState();
}

class _DcMotionState extends State<DcMotion> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.seconds * 1000).round().clamp(1, 600000)),
  );

  @override
  void initState() {
    super.initState();
    if (widget.seconds > 0) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Offset _at(double f) {
    final p = widget.points;
    var total = 0.0;
    for (var i = 1; i < p.length; i++) {
      total += (p[i] - p[i - 1]).distance;
    }
    var left = total * f.clamp(0.0, 1.0);
    for (var i = 1; i < p.length; i++) {
      final seg = (p[i] - p[i - 1]).distance;
      if (left <= seg || i == p.length - 1) {
        final k = seg == 0 ? 0.0 : (left / seg).clamp(0.0, 1.0);
        return Offset.lerp(p[i - 1], p[i], k)!;
      }
      left -= seg;
    }
    return p.last;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.translate(
        offset: _at(widget.seconds > 0 ? _ease(widget.timing, _c.value) : 0),
        child: child,
      ),
    );
  }
}
