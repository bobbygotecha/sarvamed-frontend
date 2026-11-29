import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// A CSS length: `px + pct * base`. Enough to evaluate the `calc()` the
/// designs use.
class Dim {
  const Dim(this.px, [this.pct = 0]);
  final double px;
  final double pct;

  bool get hasPct => pct != 0;
  double resolve(double base) => px + pct * base;
  Dim plus(Dim o) => Dim(px + o.px, pct + o.pct);
  Dim minus(Dim o) => Dim(px - o.px, pct - o.pct);
  Dim times(double k) => Dim(px * k, pct * k);
}

/// Splits [s] on [sep] where [sep] is not inside parentheses or quotes.
List<String> splitTop(String s, String sep) {
  final out = <String>[];
  var depth = 0;
  String? quote;
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (quote != null) {
      b.write(ch);
      if (ch == quote) quote = null;
      continue;
    }
    if (ch == '"' || ch == "'") {
      quote = ch;
      b.write(ch);
      continue;
    }
    if (ch == '(') depth++;
    if (ch == ')') depth--;
    if (depth == 0 && ch == sep) {
      out.add(b.toString());
      b.clear();
      continue;
    }
    b.write(ch);
  }
  out.add(b.toString());
  return out;
}

/// Splits on whitespace outside parentheses.
List<String> splitSpace(String s) {
  final out = <String>[];
  var depth = 0;
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch == '(') depth++;
    if (ch == ')') depth--;
    if (depth == 0 && (ch == ' ' || ch == '\n' || ch == '\t')) {
      if (b.isNotEmpty) {
        out.add(b.toString());
        b.clear();
      }
      continue;
    }
    b.write(ch);
  }
  if (b.isNotEmpty) out.add(b.toString());
  return out;
}

/// Parses an inline style string into a map; later declarations win.
Map<String, String> parseCss(String css) {
  final out = <String, String>{};
  for (final d in splitTop(css, ';')) {
    final i = d.indexOf(':');
    if (i < 0) continue;
    final k = d.substring(0, i).trim().toLowerCase();
    final v = d.substring(i + 1).trim();
    if (k.isEmpty) continue;
    out[k] = v;
  }
  return out;
}

// ---------------------------------------------------------------------------
// Lengths

Dim? parseDim(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  if (s.isEmpty || s == 'auto' || s == 'none' || s == 'inherit') return null;
  if (s.startsWith('calc(') && s.endsWith(')')) {
    return _Calc(s.substring(5, s.length - 1)).parse();
  }
  return _parseLen(s);
}

Dim? _parseLen(String s) {
  if (s.endsWith('%')) {
    final v = double.tryParse(s.substring(0, s.length - 1));
    return v == null ? null : Dim(0, v / 100);
  }
  if (s.endsWith('px')) {
    final v = double.tryParse(s.substring(0, s.length - 2));
    return v == null ? null : Dim(v);
  }
  final v = double.tryParse(s);
  return v == null ? null : Dim(v);
}

double? parsePx(String? raw) {
  final d = parseDim(raw);
  return d?.px;
}

class _Calc {
  _Calc(this.s);
  final String s;
  int i = 0;

  Dim? parse() {
    try {
      return _expr();
    } catch (_) {
      return null;
    }
  }

  void _ws() {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
  }

  Dim _expr() {
    var v = _term();
    while (true) {
      _ws();
      if (i >= s.length) break;
      final c = s[i];
      if (c == '+' || c == '-') {
        i++;
        final r = _term();
        v = c == '+' ? v.plus(r) : v.minus(r);
      } else {
        break;
      }
    }
    return v;
  }

  Dim _term() {
    var v = _factor();
    while (true) {
      _ws();
      if (i >= s.length) break;
      final c = s[i];
      if (c == '*' || c == '/') {
        i++;
        final r = _factor();
        if (c == '*') {
          v = r.pct == 0 ? v.times(r.px) : r.times(v.px);
        } else {
          v = v.times(1 / r.px);
        }
      } else {
        break;
      }
    }
    return v;
  }

  Dim _factor() {
    _ws();
    if (s.startsWith('calc(', i)) {
      i += 5;
      final v = _expr();
      _ws();
      i++;
      return v;
    }
    if (s[i] == '(') {
      i++;
      final v = _expr();
      _ws();
      i++;
      return v;
    }
    final start = i;
    while (i < s.length && s[i] != ' ' && s[i] != ')' && s[i] != '(') {
      i++;
    }
    final d = _parseLen(s.substring(start, i));
    if (d == null) throw const FormatException('bad calc');
    return d;
  }
}

// ---------------------------------------------------------------------------
// Colours

class Rgba {
  const Rgba(this.r, this.g, this.b, this.a);
  final int r;
  final int g;
  final int b;
  final double a;

  Color toColor() => Color.fromARGB((a * 255).round().clamp(0, 255).toInt(), r, g, b);

  String get hex {
    String h(int v) => v.toRadixString(16).padLeft(2, '0');
    return '#${h(r)}${h(g)}${h(b)}';
  }

  Rgba withAlpha(double alpha) => Rgba(r, g, b, alpha);
}

const _named = <String, Rgba>{
  'white': Rgba(255, 255, 255, 1),
  'black': Rgba(0, 0, 0, 1),
  'red': Rgba(255, 0, 0, 1),
};

Rgba? parseRgba(String? raw, {Rgba? current}) {
  if (raw == null) return null;
  final s = raw.trim().toLowerCase();
  if (s.isEmpty) return null;
  if (s == 'transparent') return const Rgba(0, 0, 0, 0);
  if (s == 'currentcolor') return current;
  if (s == 'inherit' || s == 'none' || s == 'initial') return null;
  final nm = _named[s];
  if (nm != null) return nm;
  if (s.startsWith('#')) {
    var h = s.substring(1);
    if (h.length == 3 || h.length == 4) {
      h = h.split('').map((c) => '$c$c').join();
    }
    if (h.length != 6 && h.length != 8) return null;
    final v = int.tryParse(h.substring(0, 6), radix: 16);
    if (v == null) return null;
    var a = 1.0;
    if (h.length == 8) {
      final av = int.tryParse(h.substring(6, 8), radix: 16);
      if (av != null) a = av / 255;
    }
    return Rgba((v >> 16) & 255, (v >> 8) & 255, v & 255, a);
  }
  if (s.startsWith('rgb')) {
    final open = s.indexOf('(');
    final close = s.lastIndexOf(')');
    if (open < 0 || close < 0) return null;
    final parts = s
        .substring(open + 1, close)
        .split(RegExp(r'[,\s/]+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.length < 3) return null;
    int comp(String p) {
      if (p.endsWith('%')) {
        return ((double.tryParse(p.substring(0, p.length - 1)) ?? 0) * 2.55)
            .round()
            .clamp(0, 255)
            .toInt();
      }
      return (double.tryParse(p) ?? 0).round().clamp(0, 255).toInt();
    }

    var a = 1.0;
    if (parts.length > 3) {
      final p = parts[3];
      if (p.endsWith('%')) {
        a = (double.tryParse(p.substring(0, p.length - 1)) ?? 100) / 100;
      } else {
        a = double.tryParse(p) ?? 1;
      }
    }
    return Rgba(comp(parts[0]), comp(parts[1]), comp(parts[2]), a.clamp(0.0, 1.0).toDouble());
  }
  return null;
}

Color? parseColor(String? raw, {Rgba? current}) =>
    parseRgba(raw, current: current)?.toColor();

// ---------------------------------------------------------------------------
// Shadows and borders

class ShadowSpec {
  const ShadowSpec(this.inset, this.dx, this.dy, this.blur, this.spread, this.color);
  final bool inset;
  final double dx;
  final double dy;
  final double blur;
  final double spread;
  final Color color;
}

List<ShadowSpec> parseShadows(String? raw, {Rgba? current}) {
  if (raw == null) return const [];
  final t = raw.trim();
  if (t.isEmpty || t == 'none') return const [];
  final out = <ShadowSpec>[];
  for (final part in splitTop(t, ',')) {
    final tokens = splitSpace(part.trim());
    var inset = false;
    final nums = <double>[];
    Color? color;
    for (final tok in tokens) {
      if (tok == 'inset') {
        inset = true;
        continue;
      }
      final d = double.tryParse(tok.endsWith('px') ? tok.substring(0, tok.length - 2) : tok);
      if (d != null) {
        nums.add(d);
        continue;
      }
      color = parseColor(tok, current: current) ?? color;
    }
    if (nums.length < 2) continue;
    out.add(ShadowSpec(
      inset,
      nums[0],
      nums[1],
      nums.length > 2 ? nums[2] : 0,
      nums.length > 3 ? nums[3] : 0,
      color ?? const Color(0x33000000),
    ));
  }
  return out;
}

class BorderSpec {
  const BorderSpec(this.width, this.dashed, this.color);
  final double width;
  final bool dashed;
  final Color color;
}

BorderSpec? parseBorder(String? raw, {Rgba? current}) {
  if (raw == null) return null;
  final t = raw.trim();
  if (t.isEmpty || t == '0' || t == 'none') return null;
  double? w;
  var dashed = false;
  var none = false;
  Color? c;
  for (final tok in splitSpace(t)) {
    if (tok == 'solid') continue;
    if (tok == 'dashed' || tok == 'dotted') {
      dashed = true;
      continue;
    }
    if (tok == 'none' || tok == 'hidden') {
      none = true;
      continue;
    }
    final d = double.tryParse(tok.endsWith('px') ? tok.substring(0, tok.length - 2) : tok);
    if (d != null) {
      w = d;
      continue;
    }
    c = parseColor(tok, current: current) ?? c;
  }
  if (none || w == null || w <= 0) return null;
  return BorderSpec(w, dashed, c ?? (current ?? const Rgba(0, 0, 0, 1)).toColor());
}

// ---------------------------------------------------------------------------
// Radii

class Radii {
  const Radii(this.tl, this.tr, this.br, this.bl);
  static const zero = Radii(Dim(0), Dim(0), Dim(0), Dim(0));
  final Dim tl;
  final Dim tr;
  final Dim br;
  final Dim bl;

  bool get isZero =>
      tl.px == 0 && tl.pct == 0 && tr.px == 0 && tr.pct == 0 && br.px == 0 && br.pct == 0 && bl.px == 0 && bl.pct == 0;

  static Radii parse(String? raw) {
    if (raw == null) return zero;
    final t = splitSpace(raw.split('/').first.trim()).map(parseDim).toList();
    if (t.isEmpty || t.any((e) => e == null)) return zero;
    final v = t.map((e) => e!).toList();
    if (v.length == 1) return Radii(v[0], v[0], v[0], v[0]);
    if (v.length == 2) return Radii(v[0], v[1], v[0], v[1]);
    if (v.length == 3) return Radii(v[0], v[1], v[2], v[1]);
    return Radii(v[0], v[1], v[2], v[3]);
  }

  RRect rrect(Rect r) {
    Radius rad(Dim d) {
      final x = math.max(0.0, d.resolve(r.width));
      final y = math.max(0.0, d.pct != 0 ? d.px + d.pct * r.height : d.px);
      return Radius.elliptical(x, y);
    }

    var a = rad(tl);
    var b = rad(tr);
    var c = rad(br);
    var d = rad(bl);
    final w = r.width;
    final h = r.height;
    var f = 1.0;
    void chk(double room, double sum) {
      if (sum > room && sum > 0) f = math.min(f, room / sum);
    }

    chk(w, a.x + b.x);
    chk(w, d.x + c.x);
    chk(h, a.y + d.y);
    chk(h, b.y + c.y);
    if (f < 1) {
      a = Radius.elliptical(a.x * f, a.y * f);
      b = Radius.elliptical(b.x * f, b.y * f);
      c = Radius.elliptical(c.x * f, c.y * f);
      d = Radius.elliptical(d.x * f, d.y * f);
    }
    return RRect.fromRectAndCorners(
      r,
      topLeft: a,
      topRight: b,
      bottomRight: c,
      bottomLeft: d,
    );
  }
}

// ---------------------------------------------------------------------------
// Gradients

class GStop {
  const GStop(this.color, this.pos);
  final Rgba color;
  final Dim? pos;
}

class GradLayer {
  GradLayer.linear(this.angle, this.stops)
      : radial = false,
        circle = false,
        rx = null,
        ry = null,
        sizeKw = null,
        cx = const Dim(0, 0.5),
        cy = const Dim(0, 0.5);

  GradLayer.radial({
    required this.circle,
    required this.rx,
    required this.ry,
    required this.sizeKw,
    required this.cx,
    required this.cy,
    required this.stops,
  })  : radial = true,
        angle = 180;

  final bool radial;
  final double angle;
  final bool circle;
  final Dim? rx;
  final Dim? ry;
  final String? sizeKw;
  final Dim cx;
  final Dim cy;
  final List<GStop> stops;

  static GradLayer? parse(String raw, {Rgba? current}) {
    final s = raw.trim();
    final open = s.indexOf('(');
    if (open < 0 || !s.endsWith(')')) return null;
    final fn = s.substring(0, open).trim();
    final args = splitTop(s.substring(open + 1, s.length - 1), ',').map((e) => e.trim()).toList();
    if (args.isEmpty) return null;
    if (fn == 'linear-gradient') {
      var angle = 180.0;
      var from = 0;
      final first = args.first;
      if (first.endsWith('deg')) {
        angle = double.tryParse(first.substring(0, first.length - 3)) ?? 180;
        from = 1;
      } else if (first.startsWith('to ')) {
        from = 1;
        final k = first.substring(3).split(' ').toSet();
        if (k.contains('top') && k.contains('right')) {
          angle = 45;
        } else if (k.contains('top') && k.contains('left')) {
          angle = 315;
        } else if (k.contains('bottom') && k.contains('right')) {
          angle = 135;
        } else if (k.contains('bottom') && k.contains('left')) {
          angle = 225;
        } else if (k.contains('top')) {
          angle = 0;
        } else if (k.contains('right')) {
          angle = 90;
        } else if (k.contains('left')) {
          angle = 270;
        } else {
          angle = 180;
        }
      }
      final stops = _stops(args.sublist(from), current);
      if (stops.length < 2) return null;
      return GradLayer.linear(angle, stops);
    }
    if (fn == 'radial-gradient') {
      var from = 0;
      var circle = false;
      Dim? rx;
      Dim? ry;
      String? kw;
      var cx = const Dim(0, 0.5);
      var cy = const Dim(0, 0.5);
      final first = args.first;
      final firstTok = splitSpace(first);
      if (firstTok.isNotEmpty && parseRgba(firstTok.first, current: current) == null) {
        from = 1;
        final parts = first.split(' at ');
        final left = splitSpace(parts.first);
        final lens = <Dim>[];
        for (final t in left) {
          if (t == 'circle') {
            circle = true;
          } else if (t == 'ellipse') {
            circle = false;
          } else if (t.contains('side') || t.contains('corner')) {
            kw = t;
          } else {
            final d = parseDim(t);
            if (d != null) lens.add(d);
          }
        }
        if (lens.length == 1) {
          rx = lens[0];
          ry = circle ? lens[0] : null;
        } else if (lens.length >= 2) {
          rx = lens[0];
          ry = lens[1];
        }
        if (parts.length > 1) {
          final pos = splitSpace(parts[1]);
          Dim? comp(String t, bool horizontal) {
            if (t == 'center') return const Dim(0, 0.5);
            if (t == 'left' || t == 'top') return const Dim(0, 0);
            if (t == 'right' || t == 'bottom') return const Dim(0, 1);
            return parseDim(t);
          }

          if (pos.isNotEmpty) cx = comp(pos[0], true) ?? cx;
          if (pos.length > 1) {
            cy = comp(pos[1], false) ?? cy;
          } else if (pos.isNotEmpty && (pos[0] == 'top' || pos[0] == 'bottom')) {
            cy = comp(pos[0], false) ?? cy;
            cx = const Dim(0, 0.5);
          }
        }
      }
      final stops = _stops(args.sublist(from), current);
      if (stops.length < 2) return null;
      return GradLayer.radial(
        circle: circle,
        rx: rx,
        ry: ry,
        sizeKw: kw,
        cx: cx,
        cy: cy,
        stops: stops,
      );
    }
    return null;
  }

  static List<GStop> _stops(List<String> args, Rgba? current) {
    final out = <GStop>[];
    for (final a in args) {
      final tok = splitSpace(a);
      if (tok.isEmpty) continue;
      final c = parseRgba(tok.first, current: current);
      if (c == null) continue;
      Dim? pos;
      if (tok.length > 1) pos = parseDim(tok.last);
      out.add(GStop(c, pos));
    }
    return out;
  }

  /// Colours and positions after filling in unspecified stops.
  (List<Color>, List<double>) _resolve(double length) {
    final n = stops.length;
    final pos = List<double?>.filled(n, null);
    for (var i = 0; i < n; i++) {
      final p = stops[i].pos;
      if (p != null) pos[i] = p.hasPct ? p.pct : (length > 0 ? p.px / length : 0);
    }
    pos[0] ??= 0;
    pos[n - 1] ??= 1;
    var i = 0;
    while (i < n) {
      if (pos[i] != null) {
        i++;
        continue;
      }
      final start = i - 1;
      var end = i;
      while (pos[end] == null) {
        end++;
      }
      final a = pos[start]!;
      final b = pos[end]!;
      for (var k = start + 1; k < end; k++) {
        pos[k] = a + (b - a) * (k - start) / (end - start);
      }
      i = end + 1;
    }
    final outPos = <double>[];
    var prev = 0.0;
    for (final p in pos) {
      final v = math.max(prev, p!);
      outPos.add(v.clamp(0.0, 1.0).toDouble());
      prev = v;
    }
    final colors = <Color>[];
    for (var k = 0; k < n; k++) {
      var c = stops[k].color;
      if (c.a == 0) {
        Rgba? nb;
        for (var j = k - 1; j >= 0; j--) {
          if (stops[j].color.a > 0) {
            nb = stops[j].color;
            break;
          }
        }
        if (nb == null) {
          for (var j = k + 1; j < n; j++) {
            if (stops[j].color.a > 0) {
              nb = stops[j].color;
              break;
            }
          }
        }
        if (nb != null) c = Rgba(nb.r, nb.g, nb.b, 0);
      }
      colors.add(c.toColor());
    }
    return (colors, outPos);
  }

  ui.Shader shader(Rect r) {
    if (!radial) {
      final a = angle * math.pi / 180;
      final dx = math.sin(a);
      final dy = -math.cos(a);
      final len = (r.width * dx).abs() + (r.height * dy).abs();
      final c = r.center;
      final start = Offset(c.dx - dx * len / 2, c.dy - dy * len / 2);
      final end = Offset(c.dx + dx * len / 2, c.dy + dy * len / 2);
      final (colors, pos) = _resolve(len);
      return ui.Gradient.linear(start, end, colors, pos);
    }
    final center = Offset(r.left + cx.resolve(r.width), r.top + cy.resolve(r.height));
    double radX;
    double radY;
    final dxNear = math.min((center.dx - r.left).abs(), (r.right - center.dx).abs());
    final dyNear = math.min((center.dy - r.top).abs(), (r.bottom - center.dy).abs());
    final dxFar = math.max((center.dx - r.left).abs(), (r.right - center.dx).abs());
    final dyFar = math.max((center.dy - r.top).abs(), (r.bottom - center.dy).abs());
    if (rx != null) {
      radX = rx!.resolve(r.width);
      radY = ry != null ? ry!.resolve(r.height) : radX;
    } else {
      switch (sizeKw) {
        case 'closest-side':
          radX = dxNear;
          radY = dyNear;
          if (circle) radX = radY = math.min(dxNear, dyNear);
        case 'farthest-side':
          radX = dxFar;
          radY = dyFar;
          if (circle) radX = radY = math.max(dxFar, dyFar);
        case 'closest-corner':
          radX = dxNear * math.sqrt2;
          radY = dyNear * math.sqrt2;
          if (circle) radX = radY = math.sqrt(dxNear * dxNear + dyNear * dyNear);
        default:
          radX = dxFar * math.sqrt2;
          radY = dyFar * math.sqrt2;
          if (circle) radX = radY = math.sqrt(dxFar * dxFar + dyFar * dyFar);
      }
    }
    radX = math.max(radX, 0.01);
    radY = math.max(radY, 0.01);
    final (colors, pos) = _resolve(radX);
    Float64List? matrix;
    if ((radX - radY).abs() > 0.01) {
      final m = Matrix4.identity()
        ..translate(center.dx, center.dy)
        ..scale(1.0, radY / radX)
        ..translate(-center.dx, -center.dy);
      matrix = m.storage;
    }
    return ui.Gradient.radial(center, radX, colors, pos, TileMode.clamp, matrix);
  }
}

// ---------------------------------------------------------------------------
// Transforms

class TransformSpec {
  const TransformSpec(this.matrix, this.fracX, this.fracY, this.originX, this.originY, this.isHidden);
  final Matrix4 matrix;
  final double fracX;
  final double fracY;
  final double originX;
  final double originY;

  /// `scale(0)`: the element is collapsed to nothing.
  final bool isHidden;

  static TransformSpec? parse(String? raw, String? origin) {
    if (raw == null) return null;
    final t = raw.trim();
    if (t.isEmpty || t == 'none') return null;
    final m = Matrix4.identity();
    var fx = 0.0;
    var fy = 0.0;
    var hidden = false;
    final re = RegExp(r'([a-zA-Z0-9]+)\(([^)]*)\)');
    for (final match in re.allMatches(t)) {
      final name = match.group(1)!;
      final args = match.group(2)!.split(',').map((e) => e.trim()).toList();
      final d = args.map(parseDim).toList();
      double px(int i) => (i < d.length ? d[i]?.px : null) ?? 0;
      double pc(int i) => (i < d.length ? d[i]?.pct : null) ?? 0;
      switch (name) {
        case 'translate':
          fx += pc(0);
          fy += pc(1);
          m.translate(px(0), px(1));
        case 'translateX':
          fx += pc(0);
          m.translate(px(0), 0.0);
        case 'translateY':
          fy += pc(0);
          m.translate(0.0, px(0));
        case 'scale':
          final sx = d.isNotEmpty ? (d[0]?.px ?? 1) : 1.0;
          final sy = d.length > 1 ? (d[1]?.px ?? sx) : sx;
          if (sx == 0 || sy == 0) hidden = true;
          m.scale(sx, sy, 1.0);
        case 'scaleX':
          final sx = d.isNotEmpty ? (d[0]?.px ?? 1) : 1.0;
          if (sx == 0) hidden = true;
          m.scale(sx, 1.0, 1.0);
        case 'scaleY':
          final sy = d.isNotEmpty ? (d[0]?.px ?? 1) : 1.0;
          if (sy == 0) hidden = true;
          m.scale(1.0, sy, 1.0);
        case 'rotate':
          final a = args.isNotEmpty ? double.tryParse(args[0].replaceAll('deg', '')) : null;
          if (a != null) m.rotateZ(a * math.pi / 180);
        default:
          break;
      }
    }
    var ox = 0.5;
    var oy = 0.5;
    if (origin != null) {
      final parts = splitSpace(origin.trim());
      double? f(String s, bool horizontal) {
        if (s == 'left' || s == 'top') return 0;
        if (s == 'right' || s == 'bottom') return 1;
        if (s == 'center') return 0.5;
        final dm = parseDim(s);
        if (dm == null) return null;
        return dm.hasPct ? dm.pct : (dm.px == 0 ? 0 : null);
      }

      if (parts.isNotEmpty) ox = f(parts[0], true) ?? 0.5;
      if (parts.length > 1) oy = f(parts[1], false) ?? 0.5;
    }
    return TransformSpec(m, fx, fy, ox, oy, hidden);
  }
}

// ---------------------------------------------------------------------------
// Background

class BgSpec {
  const BgSpec(this.color, this.layers);
  final Color? color;
  final List<GradLayer> layers;
  bool get isEmpty => color == null && layers.isEmpty;
}

BgSpec parseBackground(Map<String, String> css, {Rgba? current}) {
  Color? color;
  final layers = <GradLayer>[];
  void take(String v) {
    for (final part in splitTop(v, ',')) {
      final p = part.trim();
      if (p.isEmpty || p == 'none') continue;
      if (p.contains('gradient(')) {
        final i = p.indexOf('gradient(');
        final start = p.lastIndexOf(' ', i) + 1;
        final g = GradLayer.parse(p.substring(start), current: current);
        if (g != null) layers.add(g);
        final rest = p.substring(0, start).trim();
        final c = parseColor(rest, current: current);
        if (c != null) color = c;
        continue;
      }
      final c = parseColor(p, current: current);
      if (c != null) color = c;
    }
  }

  final bg = css['background'];
  if (bg != null) take(bg);
  final bi = css['background-image'];
  if (bi != null) take(bi);
  final bc = css['background-color'];
  if (bc != null) {
    final c = parseColor(bc, current: current);
    if (c != null) color = c;
  }
  return BgSpec(color, layers);
}
