import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'css.dart';
import 'dc_node.dart';
import 'dc_widgets.dart';

/// What the parent tells a child about the space it is given.
class Env {
  const Env({this.bw = true, this.bh = true, this.fw = true});

  /// Width constraint is finite.
  final bool bw;

  /// Height constraint is finite.
  final bool bh;

  /// The child should fill the width it is given (block-level behaviour).
  final bool fw;

  Env copy({bool? bw, bool? bh, bool? fw}) => Env(bw: bw ?? this.bw, bh: bh ?? this.bh, fw: fw ?? this.fw);
}

typedef DcHrefHandler = void Function(BuildContext context, String href);
typedef DcActionHandler = void Function(BuildContext context, DcNode node);

const _inlineTags = {'span', 'b', 'a', 's', 'i', 'em', 'strong', 'u', 'small', 'code', 'mark', 'abbr', 'sub', 'sup', 'label'};

const _textKeys = {
  'color',
  'font-size',
  'font-weight',
  'font-family',
  'font-style',
  'font',
  'letter-spacing',
  'line-height',
  'text-decoration',
  'text-transform',
  'white-space',
  'font-variant-numeric',
  'vertical-align',
  'text-align',
  'text-overflow',
  'cursor',
  'transition',
  'animation',
  'animation-delay',
  'display',
  'text-wrap',
};

// ---------------------------------------------------------------------------
// Inherited text properties

class TextCtx {
  const TextCtx({
    this.color = const Rgba(16, 36, 62, 1),
    this.size = 16,
    this.weight = 400,
    this.family = 'jakarta',
    this.letter = 0,
    this.lhMul,
    this.lhPx,
    this.align = TextAlign.left,
    this.nowrap = false,
    this.ellipsis = false,
    this.tabular = false,
    this.lineThrough = false,
    this.underline = false,
    this.italic = false,
  });

  final Rgba color;
  final double size;
  final int weight;
  final String family;
  final double letter;
  final double? lhMul;
  final double? lhPx;
  final TextAlign align;
  final bool nowrap;
  final bool ellipsis;
  final bool tabular;
  final bool lineThrough;
  final bool underline;
  final bool italic;

  TextCtx derive(Map<String, String> css, String tag) {
    var color = this.color;
    var weight = this.weight;
    var lineThrough = this.lineThrough;
    var lhMul = this.lhMul;
    var lhPx = this.lhPx;
    var family = this.family;
    if (tag == 'a' && !css.containsKey('color')) color = const Rgba(25, 58, 101, 1);
    if (tag == 'b' || tag == 'strong' || tag == 'h1' || tag == 'h2') weight = 700;
    if (tag == 's') lineThrough = true;

    final c = parseRgba(css['color'], current: color);
    if (c != null) color = c;

    var size = this.size;
    final fs = css['font-size'];
    if (fs != null) {
      final px = parsePx(fs);
      if (px != null) size = px;
    }

    final fw = css['font-weight'];
    if (fw != null) {
      if (fw == 'bold') {
        weight = 700;
      } else if (fw == 'normal') {
        weight = 400;
      } else {
        final v = int.tryParse(fw);
        if (v != null) weight = v;
      }
    }

    final ff = css['font-family'];
    if (ff != null) {
      final l = ff.toLowerCase();
      if (l.contains('caveat')) {
        family = 'caveat';
      } else if (l.contains('georgia')) {
        family = 'serif';
      } else if (l.contains('monospace')) {
        family = 'mono';
      } else if (l.contains('devanagari')) {
        family = 'devanagari';
      } else if (l.contains('jakarta')) {
        family = 'jakarta';
      }
    }

    var letter = this.letter;
    final ls = css['letter-spacing'];
    if (ls != null) {
      if (ls == 'normal') {
        letter = 0;
      } else if (ls.endsWith('em')) {
        letter = (double.tryParse(ls.substring(0, ls.length - 2)) ?? 0) * size;
      } else {
        letter = parsePx(ls) ?? 0;
      }
    }

    final lh = css['line-height'];
    if (lh != null) {
      if (lh == 'normal') {
        lhMul = null;
        lhPx = null;
      } else if (lh.endsWith('px')) {
        lhPx = parsePx(lh);
        lhMul = null;
      } else if (lh.endsWith('%')) {
        lhMul = (double.tryParse(lh.substring(0, lh.length - 1)) ?? 100) / 100;
        lhPx = null;
      } else {
        final v = double.tryParse(lh);
        if (v != null) {
          lhMul = v;
          lhPx = null;
        }
      }
    }

    var align = this.align;
    final ta = css['text-align'];
    if (ta == 'center') {
      align = TextAlign.center;
    } else if (ta == 'right' || ta == 'end') {
      align = TextAlign.right;
    } else if (ta == 'left' || ta == 'start') {
      align = TextAlign.left;
    } else if (ta == 'justify') {
      align = TextAlign.justify;
    }

    var nowrap = this.nowrap;
    final ws = css['white-space'];
    if (ws != null) nowrap = ws == 'nowrap' || ws == 'pre';

    var ellipsis = this.ellipsis;
    final to = css['text-overflow'];
    if (to != null) ellipsis = to == 'ellipsis';

    var underline = this.underline;
    final td = css['text-decoration'];
    if (td != null) {
      lineThrough = td.contains('line-through');
      underline = td.contains('underline');
    }

    var tabular = this.tabular;
    final fvn = css['font-variant-numeric'];
    if (fvn != null) tabular = fvn.contains('tabular');

    var italic = this.italic;
    final fst = css['font-style'];
    if (fst != null) italic = fst == 'italic';

    return TextCtx(
      color: color,
      size: size,
      weight: weight,
      family: family,
      letter: letter,
      lhMul: lhMul,
      lhPx: lhPx,
      align: align,
      nowrap: nowrap,
      ellipsis: ellipsis,
      tabular: tabular,
      lineThrough: lineThrough,
      underline: underline,
      italic: italic,
    );
  }

  TextStyle style() {
    String fam;
    List<String> fb;
    switch (family) {
      case 'caveat':
        fam = 'Caveat';
        fb = const ['PlusJakartaSans'];
      case 'devanagari':
        fam = 'NotoSansDevanagari';
        fb = const ['PlusJakartaSans'];
      case 'serif':
        fam = 'Georgia';
        fb = const ['Times New Roman', 'serif'];
      case 'mono':
        fam = 'Menlo';
        fb = const ['Courier', 'monospace'];
      default:
        fam = 'PlusJakartaSans';
        fb = const ['NotoSansDevanagari'];
    }
    double? h;
    if (lhMul != null && lhMul! > 0.01) {
      h = lhMul;
    } else if (lhPx != null && lhPx! > 0.5) {
      h = lhPx! / size;
    }
    final w = (weight ~/ 100).clamp(1, 9).toInt();
    TextDecoration deco = TextDecoration.none;
    if (lineThrough && underline) {
      deco = TextDecoration.combine([TextDecoration.lineThrough, TextDecoration.underline]);
    } else if (lineThrough) {
      deco = TextDecoration.lineThrough;
    } else if (underline) {
      deco = TextDecoration.underline;
    }
    return TextStyle(
      inherit: false,
      color: color.toColor(),
      fontSize: size,
      textBaseline: TextBaseline.alphabetic,
      fontWeight: FontWeight.values[w - 1],
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      fontFamily: fam,
      fontFamilyFallback: fb,
      letterSpacing: letter == 0 ? null : letter,
      height: h,
      leadingDistribution: ui.TextLeadingDistribution.even,
      decoration: deco,
      fontFeatures: tabular ? [ui.FontFeature.tabularFigures()] : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Small helpers

String _display(DcNode n) {
  final d = n.css['display'];
  if (d != null) return d;
  switch (n.tag) {
    case 'span':
    case 'b':
    case 'a':
    case 's':
    case 'i':
    case 'em':
    case 'strong':
    case 'u':
    case 'small':
    case 'code':
    case 'mark':
    case 'abbr':
    case 'sub':
    case 'sup':
    case 'label':
      return 'inline';
    case 'button':
    case 'input':
    case 'img':
    case 'svg':
    case 'canvas':
    case 'textarea':
      return 'inline-block';
    default:
      return 'block';
  }
}

bool _isAbsolute(DcNode n) {
  final p = n.css['position'];
  return p == 'absolute' || p == 'fixed';
}

bool _isInlineLevel(DcNode n) {
  if (n.isText) return true;
  if (n.tag == 'br') return true;
  final d = _display(n);
  return d == 'inline' || d.startsWith('inline-');
}

bool _isPureInline(DcNode n) {
  if (!_inlineTags.contains(n.tag)) return false;
  for (final k in n.css.keys) {
    if (!_textKeys.contains(k)) return false;
  }
  final d = n.css['display'];
  return d == null || d == 'inline';
}

bool _blank(DcNode n) => n.isText && n.text!.trim().isEmpty;

List<String?> _box4(Map<String, String> css, String p) {
  var v = <String?>[null, null, null, null];
  final s = css[p];
  if (s != null) {
    final t = splitSpace(s);
    if (t.length == 1) {
      v = [t[0], t[0], t[0], t[0]];
    } else if (t.length == 2) {
      v = [t[0], t[1], t[0], t[1]];
    } else if (t.length == 3) {
      v = [t[0], t[1], t[2], t[1]];
    } else if (t.length >= 4) {
      v = [t[0], t[1], t[2], t[3]];
    }
  }
  v[0] = css['$p-top'] ?? v[0];
  v[1] = css['$p-right'] ?? v[1];
  v[2] = css['$p-bottom'] ?? v[2];
  v[3] = css['$p-left'] ?? v[3];
  return v;
}

double _px(String? s) {
  if (s == null || s == 'auto') return 0;
  return parsePx(s) ?? 0;
}

({double grow, bool none}) _flexOf(Map<String, String> css) {
  final f = css['flex'];
  if (f == null) {
    final g = double.tryParse(css['flex-grow'] ?? '');
    return (grow: g ?? 0, none: false);
  }
  final t = splitSpace(f);
  if (t.isEmpty) return (grow: 0, none: false);
  if (t[0] == 'none') return (grow: 0, none: true);
  if (t[0] == 'auto') return (grow: 1, none: false);
  final g = double.tryParse(t[0]) ?? 0;
  if (g == 0) return (grow: 0, none: true);
  return (grow: g, none: false);
}

// ---------------------------------------------------------------------------

class DcRenderer {
  DcRenderer({required this.onHref, required this.onAction});

  final DcHrefHandler onHref;
  final DcActionHandler onAction;

  /// The artboard: fills the space it is given instead of using 390 x 844.
  Widget root(DcNode n) {
    return build(n, const TextCtx(), const Env(), isRoot: true);
  }

  // --- entry --------------------------------------------------------------

  Widget build(DcNode n, TextCtx pctx, Env env, {bool abs = false, bool absFill = false, bool isRoot = false}) {
    if (n.isText) {
      return _textBlock([n], pctx, env);
    }
    if (_display(n) == 'none') return const SizedBox.shrink();
    switch (n.tag) {
      case 'svg':
        final ctx = pctx.derive(n.css, n.tag);
        return _finish(_svg(n, ctx), n, ctx, env, abs: abs, isRoot: false, absFill: absFill);
      case 'img':
        final ctx = pctx.derive(n.css, n.tag);
        return _finish(_img(n), n, ctx, env, abs: abs, isRoot: false, absFill: absFill);
      case 'canvas':
        final ctx = pctx.derive(n.css, n.tag);
        return _finish(const SizedBox.shrink(), n, ctx, env, abs: abs, isRoot: false, absFill: absFill);
      case 'input':
      case 'textarea':
        final ctx = pctx.derive(n.css, n.tag);
        return _finish(_input(n, ctx, env), n, ctx, env, abs: abs, isRoot: false, absFill: absFill);
      case 'br':
        return const SizedBox.shrink();
      default:
        return _box(n, pctx, env, abs: abs, absFill: absFill, isRoot: isRoot);
    }
  }

  // --- leaves -------------------------------------------------------------

  Widget _svg(DcNode n, TextCtx ctx) {
    final s = (n.svg ?? '').replaceAll('currentColor', ctx.color.hex);
    final root = RegExp(r'<svg([^>]*)>').firstMatch(s);
    double? w;
    double? h;
    if (root != null) {
      final a = root.group(1)!;
      w = _attrNum(a, 'width');
      h = _attrNum(a, 'height');
    }
    return SvgPicture.string(s, width: w, height: h, fit: BoxFit.contain);
  }

  double? _attrNum(String attrs, String name) {
    final m = RegExp('(?:^|\\s)$name="([^"]*)"').firstMatch(attrs);
    if (m == null) return null;
    return double.tryParse(m.group(1)!);
  }

  Widget _img(DcNode n) {
    final src = n.attrs['src'] ?? '';
    final w = parsePx(n.css['width']);
    final h = parsePx(n.css['height']);
    if (src.startsWith('assets/')) {
      return Image.asset(src, width: w, height: h, fit: BoxFit.contain);
    }
    return SizedBox(width: w, height: h);
  }

  Widget _input(DcNode n, TextCtx ctx, Env env) {
    final type = n.attrs['type'] ?? 'text';
    final isArea = n.tag == 'textarea';
    final hasW = parseDim(n.css['width']) != null || n.css.containsKey('flex');
    final field = DcInput(
      type: type,
      value: n.attrs['value'] ?? '',
      placeholder: n.attrs['placeholder'] ?? '',
      style: ctx.style(),
      hintColor: const Color(0xFF8A97AB),
      maxLength: int.tryParse(n.attrs['maxlength'] ?? ''),
      rows: isArea ? (int.tryParse(n.attrs['rows'] ?? '') ?? 3) : null,
      checked: n.attrs.containsKey('checked'),
    );
    if (type == 'checkbox') return field;
    if (!env.bw && !hasW) return SizedBox(width: 160, child: field);
    return field;
  }

  // --- text ---------------------------------------------------------------

  Widget _textBlock(List<DcNode> nodes, TextCtx ctx, Env env) {
    final spans = _inlineSpans(nodes, ctx);
    if (spans.isEmpty) return const SizedBox.shrink();
    return _text(spans, ctx);
  }

  Widget _text(List<InlineSpan> spans, TextCtx ctx) {
    return Text.rich(
      TextSpan(children: spans),
      textAlign: ctx.align,
      softWrap: !ctx.nowrap,
      maxLines: ctx.nowrap ? 1 : null,
      overflow: ctx.ellipsis ? TextOverflow.ellipsis : TextOverflow.clip,
    );
  }

  List<InlineSpan> _inlineSpans(List<DcNode> nodes, TextCtx ctx) {
    final pieces = <_Piece>[];
    var lastSpace = true;

    void trimLast() {
      if (pieces.isNotEmpty) {
        final p = pieces.last;
        if (p.text != null && p.text!.endsWith(' ')) {
          p.text = p.text!.substring(0, p.text!.length - 1);
        }
      }
    }

    void walk(List<DcNode> ns, TextCtx c) {
      for (final n in ns) {
        if (n.isText) {
          var t = n.text!.replaceAll(RegExp(r'\s+'), ' ');
          if (lastSpace && t.startsWith(' ')) t = t.substring(1);
          if (t.isEmpty) continue;
          pieces.add(_Piece.text(t, c));
          lastSpace = t.endsWith(' ');
        } else if (n.tag == 'br') {
          trimLast();
          pieces.add(_Piece.text('\n', c));
          lastSpace = true;
        } else if (_display(n) == 'none' || _isAbsolute(n)) {
          continue;
        } else if (_isPureInline(n)) {
          walk(n.children, c.derive(n.css, n.tag));
        } else {
          final w = build(n, c, const Env(bw: false, bh: false, fw: false));
          pieces.add(_Piece.widget(w));
          lastSpace = false;
        }
      }
    }

    walk(nodes, ctx);
    trimLast();
    final out = <InlineSpan>[];
    for (final p in pieces) {
      if (p.widget != null) {
        out.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: p.widget!));
      } else if (p.text != null && p.text!.isNotEmpty) {
        out.add(TextSpan(text: p.text, style: p.ctx!.style()));
      }
    }
    return out;
  }

  Widget _fillW(Widget child) => Adapt(
        transform: (c) => c.hasBoundedWidth ? c.tighten(width: c.maxWidth) : c,
        child: child,
      );

  // --- blocks ---------------------------------------------------------------

  List<Widget> _blockItems(List<DcNode> kids, TextCtx ctx, Env cenv) {
    final out = <Widget>[];
    var run = <DcNode>[];

    void flush() {
      if (run.isEmpty) return;
      final r = run;
      run = <DcNode>[];
      if (r.every(_blank)) return;
      final elems = r.where((e) => !e.isText).toList();
      final hasText = r.any((e) => e.isText && !_blank(e));
      if (!hasText && elems.length == 1 && elems.first.tag != 'br' && !_isPureInline(elems.first)) {
        out.add(build(elems.first, ctx, cenv));
        return;
      }
      final spans = _inlineSpans(r, ctx);
      if (spans.isEmpty) return;
      out.add(_text(spans, ctx));
    }

    for (final n in kids) {
      if (!n.isText && (_isAbsolute(n) || _display(n) == 'none')) continue;
      if (_isInlineLevel(n)) {
        run.add(n);
      } else {
        flush();
        out.add(build(n, ctx, cenv));
      }
    }
    flush();
    return out;
  }

  // --- flex -----------------------------------------------------------------

  double _estW(DcNode n, TextCtx pc) {
    if (n.isText) {
      final t = n.text!.replaceAll(RegExp(r'\s+'), ' ').trim();
      return t.length * pc.size * 0.56;
    }
    if (n.tag == 'br' || _display(n) == 'none') return 0;
    final wd = parseDim(n.css['width']);
    if (wd != null && !wd.hasPct) return wd.px;
    if (n.tag == 'svg') {
      final m = RegExp(r'<svg[^>]*?\swidth="([0-9.]+)"').firstMatch(n.svg ?? '');
      return double.tryParse(m?.group(1) ?? '') ?? 24;
    }
    if (n.tag == 'img') return 48;
    final c = pc.derive(n.css, n.tag);
    final pad = _box4(n.css, 'padding');
    final extra = _px(pad[1]) + _px(pad[3]);
    final kids = n.children.where((e) => !_isAbsolute(e) && _display(e) != 'none').toList();
    final d = _display(n);
    final row = (d == 'flex' || d == 'inline-flex') && n.css['flex-direction'] != 'column';
    var total = 0.0;
    if (row) {
      final gap = _px(n.css['gap']);
      var count = 0;
      for (final k in kids) {
        if (_blank(k)) continue;
        total += _estW(k, c);
        count++;
      }
      if (count > 1) total += gap * (count - 1);
    } else {
      var line = 0.0;
      for (final k in kids) {
        if (_isInlineLevel(k)) {
          line += _estW(k, c);
        } else {
          total = math.max(total, math.max(line, _estW(k, c)));
          line = 0;
        }
      }
      total = math.max(total, line);
    }
    return math.min(total + extra, 1200);
  }

  Widget _flex(
    DcNode n,
    List<DcNode> kids,
    TextCtx ctx,
    Env env, {
    required bool bwSelf,
    required bool bhSelf,
    required bool fwSelf,
    required bool hasH,
  }) {
    final css = n.css;
    final column = css['flex-direction'] == 'column' || css['flex-direction'] == 'column-reverse';
    final wrap = css['flex-wrap'] == 'wrap';
    final gap = _px(css['column-gap'] ?? css['gap']);
    final rowGap = _px(css['row-gap'] ?? css['gap']);
    final mainGap = column ? rowGap : gap;
    final align = css['align-items'];
    final justify = css['justify-content'];

    MainAxisAlignment main;
    switch (justify) {
      case 'center':
        main = MainAxisAlignment.center;
      case 'space-between':
        main = MainAxisAlignment.spaceBetween;
      case 'space-around':
        main = MainAxisAlignment.spaceAround;
      case 'space-evenly':
        main = MainAxisAlignment.spaceEvenly;
      case 'flex-end':
      case 'end':
        main = MainAxisAlignment.end;
      default:
        main = MainAxisAlignment.start;
    }

    // Gather items: elements plus anonymous text.
    final items = <DcNode>[];
    var textRun = <DcNode>[];
    void flushText() {
      if (textRun.isEmpty) return;
      if (!textRun.every(_blank)) {
        // Represent anonymous text as a span wrapper.
        items.add(DcNode.fromJson({
          't': 'span',
          'c': textRun.map((e) => e.text).toList(),
        }));
      }
      textRun = <DcNode>[];
    }

    for (final k in kids) {
      if (k.isText) {
        textRun.add(k);
        continue;
      }
      flushText();
      if (_isAbsolute(k) || _display(k) == 'none') continue;
      items.add(k);
    }
    flushText();

    if (items.isEmpty) return const SizedBox.shrink();

    final stretch = align == null || align == 'stretch' || align == 'normal';
    CrossAxisAlignment cross;
    switch (align) {
      case 'center':
        cross = CrossAxisAlignment.center;
      case 'flex-end':
      case 'end':
        cross = CrossAxisAlignment.end;
      case 'baseline':
        cross = column ? CrossAxisAlignment.start : CrossAxisAlignment.baseline;
      case 'flex-start':
      case 'start':
        cross = CrossAxisAlignment.start;
      default:
        cross = CrossAxisAlignment.start;
    }

    final mainBounded = column ? bhSelf : bwSelf;

    // Item environment.
    Env itemEnv(bool grows, bool flexible) {
      if (column) {
        return Env(bw: bwSelf, bh: grows ? bhSelf : false, fw: stretch && bwSelf && fwSelf);
      }
      return Env(bw: grows || flexible, bh: bhSelf, fw: grows);
    }

    if (wrap) {
      final ws = <Widget>[];
      for (final it in items) {
        ws.add(build(it, ctx, const Env(bw: false, bh: false, fw: false)));
      }
      return Wrap(
        direction: column ? Axis.vertical : Axis.horizontal,
        spacing: mainGap,
        runSpacing: column ? gap : rowGap,
        alignment: _wrapAlign(justify),
        crossAxisAlignment: align == 'center' ? WrapCrossAlignment.center : (align == 'flex-end' ? WrapCrossAlignment.end : WrapCrossAlignment.start),
        children: ws,
      );
    }

    final children = <Widget>[];
    var anyVisual = false;
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      final f = _flexOf(it.css);
      final grows = f.grow > 0 && mainBounded;
      final hasExplicit = parseDim(it.css['width']) != null && !column;
      final plainKinds = it.tag == 'svg' || it.tag == 'img' || it.tag == 'input' || it.tag == 'textarea';
      final flexible = !column && !grows && !f.none && !hasExplicit && !plainKinds && bwSelf && f.grow == 0;
      final env2 = itemEnv(grows, flexible);
      var w = build(it, ctx, env2);

      // Pushes (margin: auto) become spacers.
      final m = _box4(it.css, 'margin');
      final autoStart = column ? m[0] == 'auto' : m[3] == 'auto';
      final autoEnd = column ? m[2] == 'auto' : m[1] == 'auto';
      if (it.css.containsKey('background') || it.css.containsKey('border') || it.css.containsKey('background-color')) {
        anyVisual = true;
      }

      // Items with their own cross size must not be stretched.
      final alignSelf = it.css['align-self'];
      if (alignSelf != null && alignSelf != 'stretch') {
        w = Align(
          alignment: _selfAlign(alignSelf, column),
          widthFactor: column ? null : 1.0,
          heightFactor: column ? 1.0 : null,
          child: w,
        );
      } else if (stretch && !column && parseDim(it.css['height']) != null && hasH) {
        w = Align(alignment: Alignment.topCenter, heightFactor: 1, child: w);
      } else if (stretch && column && fwSelf && bwSelf && parseDim(it.css['width']) != null) {
        final mm = it.css['margin'] ?? '';
        w = Align(
          alignment: mm.contains('auto') ? Alignment.topCenter : Alignment.topLeft,
          heightFactor: 1,
          child: w,
        );
      }

      if (i > 0 && mainGap > 0) {
        children.add(column ? SizedBox(height: mainGap) : SizedBox(width: mainGap));
      }
      if (autoStart && mainBounded) children.add(const Spacer());
      if (grows) {
        children.add(Expanded(flex: math.max(1, (f.grow * 1000).round()), child: w));
      } else if (flexible) {
        final est = _estW(it, ctx);
        children.add(Flexible(flex: math.max(1, est.round()), child: w));
      } else {
        children.add(w);
      }
      if (autoEnd && mainBounded) children.add(const Spacer());
    }

    CrossAxisAlignment crossFinal = cross;
    var needIntrinsic = false;
    if (stretch) {
      if (column) {
        crossFinal = (bwSelf && fwSelf) ? CrossAxisAlignment.stretch : CrossAxisAlignment.start;
      } else if (hasH) {
        crossFinal = CrossAxisAlignment.stretch;
      } else if (anyVisual && items.length > 1) {
        crossFinal = CrossAxisAlignment.stretch;
        needIntrinsic = true;
      } else {
        crossFinal = CrossAxisAlignment.start;
      }
    }

    final inline = _display(n) == 'inline-flex';
    final size = (column || inline || !fwSelf) ? MainAxisSize.min : MainAxisSize.max;
    Widget flex = column
        ? Column(
            mainAxisAlignment: main,
            crossAxisAlignment: crossFinal,
            mainAxisSize: hasH && bhSelf ? MainAxisSize.max : MainAxisSize.min,
            textBaseline: TextBaseline.alphabetic,
            children: children,
          )
        : Row(
            mainAxisAlignment: main,
            crossAxisAlignment: crossFinal,
            mainAxisSize: size,
            textBaseline: TextBaseline.alphabetic,
            children: children,
          );
    if (needIntrinsic) flex = IntrinsicHeight(child: flex);
    return flex;
  }

  WrapAlignment _wrapAlign(String? j) {
    switch (j) {
      case 'center':
        return WrapAlignment.center;
      case 'space-between':
        return WrapAlignment.spaceBetween;
      case 'flex-end':
        return WrapAlignment.end;
      default:
        return WrapAlignment.start;
    }
  }

  Alignment _selfAlign(String v, bool column) {
    switch (v) {
      case 'center':
        return Alignment.center;
      case 'flex-end':
      case 'end':
        return column ? Alignment.topRight : Alignment.bottomCenter;
      default:
        return column ? Alignment.topLeft : Alignment.topCenter;
    }
  }

  // --- grid -----------------------------------------------------------------

  Widget _grid(
    DcNode n,
    List<DcNode> kids,
    TextCtx ctx,
    Env env, {
    required bool bwSelf,
    required bool bhSelf,
    required bool fwSelf,
  }) {
    final css = n.css;
    final els = kids.where((k) => !(k.isText && _blank(k)) && !_isAbsolute(k) && _display(k) != 'none').toList();
    if (els.isEmpty) return const SizedBox.shrink();
    final cols = _gridCols(css['grid-template-columns']);
    final place = css['place-items'] ?? css['justify-items'];
    final alignItems = css['align-items'];
    final gap = _px(css['column-gap'] ?? css['gap']);
    final rowGap = _px(css['row-gap'] ?? css['gap']);

    if (cols == null) {
      // Single column. One child with place-items: center is by far the most common.
      final centered = place == 'center';
      if (els.length == 1) {
        final w = build(els.first, ctx, Env(bw: bwSelf, bh: bhSelf, fw: !centered && fwSelf));
        if (centered) {
          return Align(alignment: Alignment.center, widthFactor: 1, heightFactor: 1, child: w);
        }
        return w;
      }
      final ws = <Widget>[];
      for (var i = 0; i < els.length; i++) {
        if (i > 0 && rowGap > 0) ws.add(SizedBox(height: rowGap));
        var w = build(els[i], ctx, Env(bw: bwSelf, bh: false, fw: !centered && fwSelf));
        if (centered) w = Align(alignment: Alignment.center, widthFactor: 1, heightFactor: 1, child: w);
        ws.add(w);
      }
      return Column(
        crossAxisAlignment: centered ? CrossAxisAlignment.center : (bwSelf && fwSelf ? CrossAxisAlignment.stretch : CrossAxisAlignment.start),
        mainAxisSize: MainAxisSize.min,
        children: ws,
      );
    }

    // Multi-column: rows of equal-height cells.
    final rows = <List<DcNode>>[];
    var cur = <DcNode>[];
    for (final e in els) {
      if (e.css['grid-column'] == '1 / -1') {
        if (cur.isNotEmpty) rows.add(cur);
        cur = <DcNode>[];
        rows.add([e]);
        continue;
      }
      cur.add(e);
      if (cur.length == cols.length) {
        rows.add(cur);
        cur = <DcNode>[];
      }
    }
    if (cur.isNotEmpty) rows.add(cur);

    final out = <Widget>[];
    for (var r = 0; r < rows.length; r++) {
      if (r > 0 && rowGap > 0) out.add(SizedBox(height: rowGap));
      final row = rows[r];
      if (row.length == 1 && row.first.css['grid-column'] == '1 / -1') {
        out.add(build(row.first, ctx, Env(bw: bwSelf, bh: false, fw: fwSelf)));
        continue;
      }
      final cells = <Widget>[];
      for (var c = 0; c < cols.length; c++) {
        if (c > 0 && gap > 0) cells.add(SizedBox(width: gap));
        final track = cols[c];
        if (c >= row.length) {
          cells.add(track.fr > 0 ? Expanded(flex: (track.fr * 1000).round(), child: const SizedBox.shrink()) : SizedBox(width: track.px));
          continue;
        }
        if (track.fr > 0 && bwSelf) {
          cells.add(Expanded(
            flex: math.max(1, (track.fr * 1000).round()),
            child: build(row[c], ctx, Env(bw: true, bh: false, fw: true)),
          ));
        } else if (track.fr > 0) {
          cells.add(build(row[c], ctx, const Env(bw: false, bh: false, fw: false)));
        } else {
          cells.add(SizedBox(width: track.px, child: build(row[c], ctx, const Env(bw: true, bh: false, fw: true))));
        }
      }
      final rowW = Row(
        crossAxisAlignment: alignItems == 'center' ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
        mainAxisSize: bwSelf ? MainAxisSize.max : MainAxisSize.min,
        children: cells,
      );
      out.add(alignItems == 'center' || row.length == 1 ? rowW : IntrinsicHeight(child: rowW));
    }
    return Column(
      crossAxisAlignment: bwSelf && fwSelf ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: out,
    );
  }

  List<_Track>? _gridCols(String? raw) {
    if (raw == null) return null;
    final out = <_Track>[];
    for (final t in splitSpace(raw)) {
      if (t.startsWith('repeat(')) {
        final inner = splitTop(t.substring(7, t.length - 1), ',');
        if (inner.length < 2) continue;
        final count = int.tryParse(inner[0].trim()) ?? 1;
        final track = _track(inner.sublist(1).join(',').trim());
        for (var i = 0; i < count; i++) {
          out.add(track);
        }
      } else {
        out.add(_track(t));
      }
    }
    return out.isEmpty ? null : out;
  }

  _Track _track(String t) {
    var s = t.trim();
    if (s.startsWith('minmax(')) {
      final parts = splitTop(s.substring(7, s.length - 1), ',');
      s = parts.last.trim();
    }
    if (s.endsWith('fr')) return _Track(fr: double.tryParse(s.substring(0, s.length - 2)) ?? 1);
    return _Track(px: parsePx(s) ?? 0);
  }

  // --- the box ----------------------------------------------------------------

  Widget _box(DcNode n, TextCtx pctx, Env env, {required bool abs, required bool absFill, required bool isRoot}) {
    final css = n.css;
    final ctx = pctx.derive(css, n.tag);
    final disp = _display(n);

    final pad = _box4(css, 'padding');
    final pt = _px(pad[0]);
    final pr = _px(pad[1]);
    final pb = _px(pad[2]);
    final pl = _px(pad[3]);

    final border = parseBorder(css['border'], current: ctx.color);
    final bTop = css.containsKey('border-top') ? parseBorder(css['border-top'], current: ctx.color) : border;
    final bRight = css.containsKey('border-right') ? parseBorder(css['border-right'], current: ctx.color) : border;
    final bBottom = css.containsKey('border-bottom') ? parseBorder(css['border-bottom'], current: ctx.color) : border;
    final bLeft = css.containsKey('border-left') ? parseBorder(css['border-left'], current: ctx.color) : border;

    final wDim = (isRoot || abs) ? null : parseDim(css['width']);
    final hDim = (isRoot || abs) ? null : parseDim(css['height']);
    final hasWpx = wDim != null && !wDim.hasPct;
    final hasHpx = hDim != null && !hDim.hasPct;

    final scrollY = css['overflow-y'] == 'auto' || css['overflow'] == 'auto' || css['overflow'] == 'scroll';
    final scrollX = css['overflow-x'] == 'auto';
    final clips = css['overflow'] == 'hidden' || css['overflow-x'] == 'hidden' || css['overflow-y'] == 'hidden';

    final bwSelf = isRoot || abs || hasWpx || env.bw;
    final bhSelf = isRoot || abs || hasHpx || env.bh;
    final fwSelf = isRoot || absFill || hasWpx || (wDim != null && wDim.hasPct && env.bw) || (env.fw && bwSelf);

    final doScrollY = scrollY && bhSelf;
    final doScrollX = scrollX && bwSelf;

    final flowKids = <DcNode>[];
    final absKids = <DcNode>[];
    for (final k in n.children) {
      if (!k.isText && _isAbsolute(k)) {
        absKids.add(k);
      } else {
        flowKids.add(k);
      }
    }

    final childBw = bwSelf && !doScrollX;
    final childFw = fwSelf && !doScrollX;
    final childBh = bhSelf && !doScrollY;

    Widget inner;
    if (n.tag == 'details') {
      inner = _details(n, flowKids, ctx, childBw, childFw);
    } else if (disp == 'flex' || disp == 'inline-flex') {
      inner = _flex(n, flowKids, ctx, env,
          bwSelf: childBw, bhSelf: childBh, fwSelf: childFw, hasH: hasHpx || isRoot);
    } else if (disp == 'grid' || disp == 'inline-grid') {
      inner = _grid(n, flowKids, ctx, env, bwSelf: childBw, bhSelf: childBh, fwSelf: childFw);
    } else {
      final count = flowKids.where((k) => !_blank(k)).length;
      final cenv = Env(bw: childBw, bh: count == 1 ? childBh : false, fw: childFw);
      final items = _blockItems(flowKids, ctx, cenv);
      if (items.isEmpty) {
        inner = const SizedBox.shrink();
      } else if (items.length == 1) {
        inner = (childFw && childBw && n.tag != 'button') ? _fillW(items.first) : items.first;
      } else {
        inner = Column(
          crossAxisAlignment: childFw && childBw ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: items,
        );
        if (hasHpx) {
          inner = OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: 0,
            maxHeight: double.infinity,
            child: inner,
          );
        }
      }
      if (n.tag == 'button' && disp != 'flex' && disp != 'inline-flex' && items.isNotEmpty) {
        inner = Center(widthFactor: 1, heightFactor: 1, child: inner);
      }
    }

    // padding (inside the scroller)
    if (pt != 0 || pr != 0 || pb != 0 || pl != 0) {
      inner = Padding(padding: EdgeInsets.fromLTRB(pl, pt, pr, pb), child: inner);
    }

    if (doScrollY) {
      inner = SingleChildScrollView(primary: false, child: inner);
    } else if (doScrollX) {
      inner = SingleChildScrollView(primary: false, scrollDirection: Axis.horizontal, child: inner);
    }

    // absolutely positioned children
    if (absKids.isNotEmpty) {
      final hasFlow = flowKids.any((k) => !_blank(k));
      final kids = <Widget>[if (hasFlow) inner];
      for (final k in absKids) {
        final spec = _absSpec(k);
        final w = build(k, ctx, const Env(bw: true, bh: true, fw: false), abs: true, absFill: spec.fillsWidth);
        kids.add(AbsChild(spec: spec, child: w));
      }
      inner = AbsStack(children: kids);
    }

    // border insets
    final bt = bTop?.width ?? 0;
    final br = bRight?.width ?? 0;
    final bb = bBottom?.width ?? 0;
    final bl = bLeft?.width ?? 0;
    if (bt != 0 || br != 0 || bb != 0 || bl != 0) {
      inner = Padding(padding: EdgeInsets.fromLTRB(bl, bt, br, bb), child: inner);
    }

    final radii = Radii.parse(css['border-radius']);
    final backdrop = _blur(css['backdrop-filter'] ?? css['-webkit-backdrop-filter']);

    if (clips || doScrollY || doScrollX) {
      inner = radii.isZero
          ? ClipRect(child: inner)
          : ClipPath(clipper: RadiiClipper(radii), clipBehavior: Clip.antiAlias, child: inner);
    }

    final bg = parseBackground(css, current: ctx.color);
    final shadows = parseShadows(css['box-shadow'], current: ctx.color);
    final spec = BoxPaintSpec(
      radii: radii,
      bg: bg.color,
      layers: bg.layers,
      shadows: shadows,
      top: bTop,
      right: bRight,
      bottom: bBottom,
      left: bLeft,
    );

    if (backdrop != null) {
      if (spec.hasOuterShadow) {
        inner = CustomPaint(painter: BoxPainter2(spec, drawFill: false), child: inner);
      }
      inner = ClipPath(
        clipper: RadiiClipper(radii),
        clipBehavior: Clip.antiAlias,
        child: dcBackdrop(
          backdrop,
          CustomPaint(painter: BoxPainter2(spec, drawShadows: false), child: inner),
        ),
      );
    } else if (spec.hasFill || spec.hasOuterShadow) {
      inner = CustomPaint(painter: BoxPainter2(spec), child: inner);
    }

    return _finish(inner, n, ctx, env, abs: abs, isRoot: isRoot, absFill: absFill, padBorderX: pl + pr + bl + br, padBorderY: pt + pb + bt + bb);
  }

  double? _blur(String? v) {
    if (v == null) return null;
    final m = RegExp(r'blur\(([0-9.]+)px\)').firstMatch(v);
    if (m == null) return null;
    return double.tryParse(m.group(1)!);
  }

  Widget _details(DcNode n, List<DcNode> kids, TextCtx ctx, bool bw, bool fw) {
    Widget? summary;
    final rest = <DcNode>[];
    for (final k in kids) {
      if (!k.isText && k.tag == 'summary' && summary == null) {
        summary = build(k, ctx, Env(bw: bw, bh: false, fw: fw));
      } else {
        rest.add(k);
      }
    }
    final body = _blockItems(rest, ctx, Env(bw: bw, bh: false, fw: fw));
    return DcDetails(
      summary: summary ?? const SizedBox.shrink(),
      initiallyOpen: n.attrs.containsKey('open'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: body,
      ),
    );
  }

  AbsSpec _absSpec(DcNode k) {
    final css = k.css;
    Dim? l = parseDim(css['left']);
    Dim? r = parseDim(css['right']);
    Dim? t = parseDim(css['top']);
    Dim? b = parseDim(css['bottom']);
    final inset = css['inset'];
    if (inset != null) {
      final parts = splitSpace(inset);
      List<String> v;
      if (parts.length == 1) {
        v = [parts[0], parts[0], parts[0], parts[0]];
      } else if (parts.length == 2) {
        v = [parts[0], parts[1], parts[0], parts[1]];
      } else if (parts.length == 3) {
        v = [parts[0], parts[1], parts[2], parts[1]];
      } else {
        v = [parts[0], parts[1], parts[2], parts[3]];
      }
      t ??= parseDim(v[0]);
      r ??= parseDim(v[1]);
      b ??= parseDim(v[2]);
      l ??= parseDim(v[3]);
    }
    final m = _box4(css, 'margin');
    return AbsSpec(
      left: l,
      right: r,
      top: t,
      bottom: b,
      width: parseDim(css['width']),
      height: parseDim(css['height']),
      mx: _px(m[3]),
      my: _px(m[0]),
    );
  }

  // --- sizing, transforms, taps and margins -----------------------------------

  Widget _finish(
    Widget core,
    DcNode n,
    TextCtx ctx,
    Env env, {
    required bool abs,
    required bool isRoot,
    required bool absFill,
    double padBorderX = 0,
    double padBorderY = 0,
  }) {
    final css = n.css;
    var w = core;

    if (!abs && !isRoot) {
      final borderBox = css['box-sizing'] == 'border-box' || n.tag == 'button' || n.tag == 'summary';
      final wDim = parseDim(css['width']);
      final hDim = parseDim(css['height']);
      final minW = parsePx(css['min-width']);
      final minH = parsePx(css['min-height']);
      final maxW = parsePx(css['max-width']);
      final maxH = parsePx(css['max-height']);
      double? wPx;
      double? hPx;
      if (wDim != null && !wDim.hasPct) wPx = borderBox ? wDim.px : wDim.px + padBorderX;
      if (hDim != null && !hDim.hasPct) hPx = borderBox ? hDim.px : hDim.px + padBorderY;
      if (wPx != null || hPx != null || minW != null || minH != null || maxW != null || maxH != null) {
        w = ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: wPx ?? minW ?? 0,
            maxWidth: wPx ?? maxW ?? double.infinity,
            minHeight: hPx ?? minH ?? 0,
            maxHeight: hPx ?? maxH ?? double.infinity,
          ),
          child: w,
        );
        if (wPx != null && env.fw && env.bw) {
          final mm = css['margin'] ?? '';
          w = Align(
            alignment: mm.contains('auto') ? Alignment.topCenter : Alignment.topLeft,
            heightFactor: 1,
            child: w,
          );
        }
      }
      if (wDim != null && wDim.hasPct && env.bw) {
        final d = wDim;
        w = Adapt(
          transform: (c) {
            if (!c.hasBoundedWidth) return c;
            final v = d.resolve(c.maxWidth).clamp(0.0, c.maxWidth).toDouble();
            return c.tighten(width: v);
          },
          child: w,
        );
        w = Align(alignment: Alignment.topLeft, heightFactor: 1, child: w);
      }
      if (hDim != null && hDim.hasPct && env.bh) {
        final d = hDim;
        w = Adapt(
          transform: (c) {
            if (!c.hasBoundedHeight) return c;
            final v = d.resolve(c.maxHeight).clamp(0.0, c.maxHeight).toDouble();
            return c.tighten(height: v);
          },
          child: w,
        );
      }
    }

    // transform / opacity / filter
    final ts = TransformSpec.parse(css['transform'], css['transform-origin']);
    if (ts != null) {
      if (ts.isHidden) {
        w = Opacity(opacity: 0, child: w);
      } else {
        w = Transform(
          transform: ts.matrix,
          alignment: FractionalOffset(ts.originX, ts.originY),
          child: w,
        );
        if (ts.fracX != 0 || ts.fracY != 0) {
          w = FractionalTranslation(translation: Offset(ts.fracX, ts.fracY), child: w);
        }
      }
    }
    final op = double.tryParse(css['opacity'] ?? '');
    if (op != null && op < 1) w = Opacity(opacity: op.clamp(0.0, 1.0).toDouble(), child: w);
    final blur = _blur(css['filter']);
    if (blur != null && blur > 0) {
      w = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur), child: w);
    }

    // taps
    final href = n.attrs['href'];
    final isTapTag = n.tag == 'a' || n.tag == 'button' || n.tag == 'summary';
    if (isTapTag && n.tag != 'summary') {
      final press = (css['transition'] ?? '').contains('transform');
      final label = n.attrs['aria-label'] ?? '';
      if (href != null && href != '#' && !href.startsWith('tel:') && !href.startsWith('http')) {
        w = DcTap(press: press, onTap: (c) => onHref(c, href), child: w);
      } else if (href == '#' && label.toLowerCase().contains('back')) {
        w = DcTap(press: press, onTap: (c) => onHref(c, '<back>'), child: w);
      } else {
        w = DcTap(press: press, onTap: (c) => onAction(c, n), child: w);
      }
    }

    // margins
    if (!abs && !isRoot) {
      final m = _box4(css, 'margin');
      final mt = _px(m[0]);
      final mr = _px(m[1]);
      final mb = _px(m[2]);
      final ml = _px(m[3]);
      final nl = math.min(ml, 0.0);
      final nr = math.min(mr, 0.0);
      final nt = math.min(mt, 0.0);
      final nb = math.min(mb, 0.0);
      final pl = math.max(ml, 0.0);
      final pr = math.max(mr, 0.0);
      final pt = math.max(mt, 0.0);
      final pb = math.max(mb, 0.0);
      if (nl != 0 || nr != 0 || nt != 0 || nb != 0) {
        final widen = (nl != 0 || nr != 0) && env.bw;
        final ex = -(nl + nr);
        w = Adapt(
          transform: (c) => widen && c.hasBoundedWidth ? c.tighten(width: c.maxWidth + ex) : c,
          offset: Offset(nl, nt),
          delta: Size(widen ? nl + nr : 0, nt + nb),
          child: w,
        );
      }
      if (pl != 0 || pr != 0 || pt != 0 || pb != 0) {
        w = Padding(padding: EdgeInsets.fromLTRB(pl, pt, pr, pb), child: w);
      }
    }
    return w;
  }
}

class _Piece {
  _Piece.text(String this.text, TextCtx this.ctx) : widget = null;
  _Piece.widget(Widget this.widget)
      : text = null,
        ctx = null;

  String? text;
  final TextCtx? ctx;
  final Widget? widget;
}

class _Track {
  const _Track({this.fr = 0, this.px = 0});
  final double fr;
  final double px;
}
