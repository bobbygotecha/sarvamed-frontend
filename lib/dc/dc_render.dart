import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../features/anatomy/anatomy_report.dart';
import '../features/anatomy/anatomy_view.dart';
import 'css.dart';
import 'dc_analysis.dart';
import 'dc_bindings.dart' show dcDataVersion;
import 'dc_anim.dart';
import 'dc_flex.dart';
import 'dc_node.dart';
import 'dc_widgets.dart';

/// What the parent tells a child about the space it is given.
class Env {
  const Env({this.bw = true, this.bh = true, this.fw = true, this.pw = false});

  /// A flex row has already turned this item's percentage width into its
  /// flex basis, so the item must not apply it again.
  final bool pw;

  /// Width constraint is finite.
  final bool bw;

  /// Height constraint is finite.
  final bool bh;

  /// The child should fill the width it is given (block-level behaviour).
  final bool fw;

  Env copy({bool? bw, bool? bh, bool? fw}) => Env(bw: bw ?? this.bw, bh: bh ?? this.bh, fw: fw ?? this.fw, pw: pw);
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
    this.balance = false,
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
  final bool balance;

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

    var balance = this.balance;
    final tw = css['text-wrap'];
    if (tw != null) balance = tw == 'balance';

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
      balance: balance,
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
    } else if (fam == 'PlusJakartaSans') {
      // line-height: normal. Chrome rounds the font's ascent and descent to
      // whole pixels separately (1.038 / 0.222 em for Plus Jakarta Sans).
      h = ((1.038 * size).round() + (0.222 * size).round()) / size;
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

class _FlexProps {
  const _FlexProps({this.grow = 0, this.shrink = 1, this.basisZero = false, this.basisPct = -1});
  final double grow;
  final double shrink;
  final bool basisZero;
  final double basisPct;
}

_FlexProps _flexOf(Map<String, String> css) {
  final f = css['flex'];
  if (f == null) {
    final g = double.tryParse(css['flex-grow'] ?? '') ?? 0;
    final sh = double.tryParse(css['flex-shrink'] ?? '') ?? 1;
    return _FlexProps(grow: g, shrink: sh);
  }
  final t = splitSpace(f);
  if (t.isEmpty) return const _FlexProps();
  if (t[0] == 'none') return const _FlexProps(grow: 0, shrink: 0);
  if (t[0] == 'auto') return const _FlexProps(grow: 1, shrink: 1);
  final g = double.tryParse(t[0]) ?? 0;
  if (t.length == 1) {
    return _FlexProps(grow: g, shrink: 1, basisZero: true);
  }
  final sh = double.tryParse(t[1]) ?? 1;
  var zero = false;
  var pct = -1.0;
  if (t.length > 2) {
    final b = t[2];
    if (b == '0' || b == '0%' || b == '0px') {
      zero = true;
    } else if (b.endsWith('%')) {
      pct = (double.tryParse(b.substring(0, b.length - 1)) ?? 0) / 100;
    }
  } else {
    zero = true;
  }
  return _FlexProps(grow: g, shrink: sh, basisZero: zero, basisPct: pct);
}

// ---------------------------------------------------------------------------

class DcRenderer {
  DcRenderer({required this.onHref, required this.onAction, this.mainScroll, this.onChanged});

  final DcHrefHandler onHref;
  final DcActionHandler onAction;

  /// Given to the screen's first vertical scroller: the screen's native
  /// chrome (compact bar, pull to refresh, status-bar tap) follows it.
  final ScrollController? mainScroll;
  bool _mainTaken = false;

  /// Asks the screen to rebuild after the renderer changed the tree itself.
  final VoidCallback? onChanged;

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
        final is3d = (n.attrs['aria-label'] ?? '').startsWith('Interactive 3D anatomy');
        final Widget inner = is3d && AnatomyView.supported
            ? ValueListenableBuilder<bool>(
                valueListenable: dcAnatomyFemale,
                builder: (_, f, __) => AnatomyView(key: ValueKey(f), female: f, showSheet: false, onOrgan: dcAnalysisOrganTapped),
              )
            : const SizedBox.shrink();
        return _finish(inner, n, ctx, env, abs: abs, isRoot: false, absFill: absFill);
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
    // flutter_svg does not draw <text>; paint those runs with Flutter's text.
    final texts = <_SvgText>[];
    final stripped = s.replaceAllMapped(RegExp(r'<text\b([^>]*)>([^<]*)</text>'), (m) {
      final t = _SvgText.parse(m.group(1)!, m.group(2)!);
      if (t != null) texts.add(t);
      return '';
    });
    final pic = SvgPicture.string(stripped, width: w, height: h, fit: BoxFit.contain);
    if (texts.isEmpty) return pic;
    final vb = RegExp(r'viewBox="([^"]*)"').firstMatch(s)?.group(1)?.split(RegExp(r'[ ,]+')).map(double.tryParse).toList();
    final vbW = vb != null && vb.length == 4 ? vb[2] : w;
    final vbH = vb != null && vb.length == 4 ? vb[3] : h;
    if (vbW == null || vbH == null) return pic;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        pic,
        Positioned.fill(child: CustomPaint(painter: _SvgTextPainter(texts, vbW, vbH))),
      ],
    );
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
      fieldKey: '$type/${n.attrs['maxlength'] ?? ''}/${n.attrs['placeholder'] ?? ''}',
      onText: type == 'text' && n.css['opacity'] == '0' ? (_) => dcDataVersion.value++ : null,
      numeric: n.css['opacity'] == '0',
      autofocus: n.css['opacity'] == '0',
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
    // A line of only inline boxes still has the parent's strut, so it is as
    // tall as a line of text in the parent's font.
    final hasText = spans.any((e) => e is TextSpan && ((e.text ?? '').trim().isNotEmpty || (e.children?.isNotEmpty ?? false)));
    if (!hasText) {
      spans = [TextSpan(text: '\u200b', style: ctx.style()), ...spans];
    }
    // RichText, not Text: Text merges Material's default style (letter
    // spacing 0.25, line height 1.43) underneath, and null fields in a span
    // inherit from it inside the engine.
    final st = ctx.style();
    final strut = StrutStyle(
      fontFamily: st.fontFamily,
      fontFamilyFallback: st.fontFamilyFallback,
      fontSize: st.fontSize,
      fontWeight: st.fontWeight,
      height: st.height,
    );
    if (ctx.balance && !ctx.nowrap && spans.every((e) => e is TextSpan)) {
      return BalancedText(text: TextSpan(style: st, children: spans), strut: strut, align: ctx.align);
    }
    return RichText(
      text: TextSpan(style: st, children: spans),
      // CSS gives every line the parent's strut: a 13px label in a 16px block
      // still sits on a line as tall as the 16px text.
      strutStyle: StrutStyle(
        fontFamily: st.fontFamily,
        fontFamilyFallback: st.fontFamilyFallback,
        fontSize: st.fontSize,
        fontWeight: st.fontWeight,
        height: st.height,
      ),
      textAlign: ctx.align,
      softWrap: !ctx.nowrap,
      maxLines: ctx.nowrap ? 1 : null,
      overflow: ctx.ellipsis ? TextOverflow.ellipsis : TextOverflow.clip,
      textScaler: TextScaler.noScaling,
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
          pieces.add(_Piece.widget(w, onBaseline: n.tag == 'svg' || n.tag == 'img'));
          lastSpace = false;
        }
      }
    }

    walk(nodes, ctx);
    trimLast();
    final out = <InlineSpan>[];
    for (final p in pieces) {
      if (p.widget != null) {
        // CSS sits an inline image/SVG on the text baseline, leaving the
        // descender gap below it. For a lone one, add that gap.
        final lone = p.onBaseline && pieces.every((q) => q.widget != null || (q.text ?? '').trim().isEmpty);
        out.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: lone ? Padding(padding: EdgeInsets.only(bottom: ctx.size * 0.25), child: p.widget!) : p.widget!,
        ));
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
      if (!hasText && elems.length == 1 && elems.first.tag != 'br' && !_isPureInline(elems.first) && !_display(elems.first).startsWith('inline-')) {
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

  FlexJustify _justifyOf(String? j) {
    switch (j) {
      case 'center':
        return FlexJustify.center;
      case 'space-between':
        return FlexJustify.between;
      case 'space-around':
        return FlexJustify.around;
      case 'space-evenly':
        return FlexJustify.evenly;
      case 'flex-end':
      case 'end':
        return FlexJustify.end;
      default:
        return FlexJustify.start;
    }
  }

  FlexAlign? _alignOfCss(String? a, {required bool column}) {
    switch (a) {
      case 'center':
        return FlexAlign.center;
      case 'flex-end':
      case 'end':
        return FlexAlign.end;
      case 'baseline':
        return column ? FlexAlign.start : FlexAlign.baseline;
      case 'flex-start':
      case 'start':
        return FlexAlign.start;
      case 'stretch':
      case 'normal':
        return FlexAlign.stretch;
      default:
        return null;
    }
  }

  Widget _col(List<Widget> children, {double gap = 0, FlexAlign align = FlexAlign.stretch, bool fill = false}) {
    return CssFlex(horizontal: false, gap: gap, align: align, fillCross: fill, children: children);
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
    final justify = css['justify-content'];
    final containerAlign = _alignOfCss(css['align-items'], column: column) ?? FlexAlign.stretch;

    // Gather items: elements plus anonymous text.
    final items = <DcNode>[];
    var textRun = <DcNode>[];
    void flushText() {
      if (textRun.isEmpty) return;
      if (!textRun.every(_blank)) {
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

    if (wrap) {
      final ws = <Widget>[];
      for (final it in items) {
        ws.add(build(it, ctx, const Env(bw: false, bh: false, fw: false)));
      }
      final al = css['align-items'];
      return Wrap(
        direction: column ? Axis.vertical : Axis.horizontal,
        spacing: mainGap,
        runSpacing: column ? gap : rowGap,
        alignment: _wrapAlign(justify),
        crossAxisAlignment:
            al == 'center' ? WrapCrossAlignment.center : (al == 'flex-end' ? WrapCrossAlignment.end : WrapCrossAlignment.start),
        children: ws,
      );
    }

    final stretching = containerAlign == FlexAlign.stretch;
    final children = <Widget>[];
    for (final it in items) {
      var f = _flexOf(it.css);
      final grows = f.grow > 0;
      var pctWidth = false;
      if (!column && f.basisPct < 0 && !f.basisZero && !it.css.containsKey('flex')) {
        final wd = parseDim(it.css['width']);
        if (wd != null && wd.hasPct && wd.px == 0) {
          f = _FlexProps(grow: f.grow, shrink: f.shrink, basisPct: wd.resolve(1.0));
          pctWidth = true;
        }
      }
      final Env itemEnv = column
          ? Env(bw: bwSelf, bh: grows && bhSelf, fw: stretching && bwSelf && fwSelf)
          : Env(bw: true, bh: stretching && hasH, fw: true, pw: pctWidth);
      final w = build(it, ctx, itemEnv);

      final m = _box4(it.css, 'margin');
      final autoStart = column ? m[0] == 'auto' : m[3] == 'auto';
      final autoEnd = column ? m[2] == 'auto' : m[1] == 'auto';

      FlexAlign? self = _alignOfCss(it.css['align-self'], column: column);
      if (self == null && stretching) {
        // A definite cross size means the item is not stretched.
        if (column && parseDim(it.css['width']) != null) {
          final mm = it.css['margin'] ?? '';
          self = mm.contains('auto') ? FlexAlign.center : FlexAlign.start;
        } else if (!column && parseDim(it.css['height']) != null) {
          self = FlexAlign.start;
        }
      }
      final minKey = column ? 'min-height' : 'min-width';
      final ov = it.css['overflow'] ?? it.css[column ? 'overflow-y' : 'overflow-x'];
      final minZero = it.css[minKey] == '0' || it.css[minKey] == '0px' || (ov != null && ov != 'visible');
      children.add(CssItem(
        grow: f.grow,
        shrink: f.shrink,
        basisZero: f.basisZero,
        basisPct: f.basisPct,
        minZero: minZero,
        autoStart: autoStart,
        autoEnd: autoEnd,
        alignSelf: self,
        child: w,
      ));
    }

    return CssFlex(
      horizontal: !column,
      gap: mainGap,
      justify: _justifyOf(justify),
      align: containerAlign,
      fillMain: !column && fwSelf && _display(n) != 'inline-flex',
      fillCross: column && fwSelf && bwSelf,
      children: children,
    );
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
      for (final e in els) {
        var w = build(e, ctx, Env(bw: bwSelf, bh: false, fw: !centered && fwSelf));
        if (centered) w = Align(alignment: Alignment.center, widthFactor: 1, heightFactor: 1, child: w);
        ws.add(w);
      }
      return _col(ws, gap: rowGap, align: centered ? FlexAlign.center : FlexAlign.stretch, fill: bwSelf && fwSelf);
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

    final align = alignItems == 'center' ? FlexAlign.center : FlexAlign.stretch;
    final out = <Widget>[];
    for (final row in rows) {
      if (row.length == 1 && row.first.css['grid-column'] == '1 / -1') {
        out.add(build(row.first, ctx, Env(bw: bwSelf, bh: false, fw: fwSelf)));
        continue;
      }
      final cells = <Widget>[];
      for (var c = 0; c < cols.length; c++) {
        final track = cols[c];
        if (c >= row.length) {
          cells.add(track.fr > 0
              ? CssItem(grow: track.fr, basisZero: true, minZero: true, child: const SizedBox.shrink())
              : SizedBox(width: track.px));
          continue;
        }
        final cell = build(row[c], ctx, const Env(bw: true, bh: false, fw: true));
        if (track.fr > 0) {
          cells.add(CssItem(grow: track.fr, basisZero: true, minZero: true, child: cell));
        } else {
          cells.add(CssItem(shrink: 0, child: SizedBox(width: track.px, child: cell)));
        }
      }
      out.add(CssFlex(
        horizontal: true,
        gap: gap,
        align: align,
        fillMain: bwSelf && fwSelf,
        children: cells,
      ));
    }
    return _col(out, gap: rowGap, align: FlexAlign.stretch, fill: bwSelf && fwSelf);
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
    final inlineLevel = disp == 'inline-flex' || disp == 'inline-block' || disp == 'inline-grid';
    final fwSelf = isRoot ||
        absFill ||
        hasWpx ||
        (wDim != null && wDim.hasPct && env.bw) ||
        (env.fw && bwSelf && !inlineLevel);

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
        inner = _col(items, fill: childFw && childBw);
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
      final main = !_mainTaken && mainScroll != null;
      if (main) _mainTaken = true;
      inner = SingleChildScrollView(
        primary: false,
        controller: main ? mainScroll : null,
        // native iOS scrolling: always rubber-bands, even when short
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: inner,
      );
    } else if (doScrollX) {
      final scroller = inner;
      final padX = pl + pr;
      final needsViewport = flowKids.any((k) => !k.isText && _flexOf(k.css).basisPct >= 0);
      final scrolled = SingleChildScrollView(
        primary: false,
        scrollDirection: Axis.horizontal,
        // full-width slides (a hero carousel) snap one at a time, like scroll-snap
        physics: needsViewport ? const PageScrollPhysics() : null,
        child: scroller,
      );
      final dots = needsViewport ? _pagerDots(n) : null;
      final paged = dots == null
          ? scrolled
          : NotificationListener<ScrollUpdateNotification>(
              onNotification: (e) {
                final m = e.metrics;
                if (m.axis != Axis.horizontal || m.viewportDimension <= 0) return false;
                final page = (m.pixels / m.viewportDimension).round().clamp(0, dots.length - 1);
                if (_setDots(dots, page)) onChanged?.call();
                return false;
              },
              child: scrolled,
            );
      inner = !needsViewport
          ? paged
          : LayoutBuilder(
              builder: (context, cons) => ViewportWidth(
                width: math.max(0.0, (cons.hasBoundedWidth ? cons.maxWidth : 390.0) - padX),
                child: paged,
              ),
            );
    }

    // absolutely positioned children
    if (absKids.isNotEmpty) {
      final hasFlow = flowKids.any((k) => !_blank(k));
      // CSS paints positioned boxes in document order, above plain in-flow
      // content. When every in-flow child is itself positioned (a header with
      // position: relative, say), a decorative blob that comes before them in
      // the document sits under them, and a negative z-index sits under all.
      final flowNow = flowKids.where((k) => !_blank(k)).toList();
      final allPositioned = flowNow.isNotEmpty && flowNow.every(_paintsAsPositioned);
      // only what comes before every positioned flow child sits under them
      final lastPositionedAt = allPositioned ? flowNow.map((k) => n.children.indexOf(k)).reduce(math.min) : -1;
      final below = <Widget>[];
      final normal = <Widget>[];
      final above = <MapEntry<int, Widget>>[];
      for (final k in absKids) {
        final spec = _absSpec(k);
        final w = build(k, ctx, const Env(bw: true, bh: true, fw: false), abs: true, absFill: spec.fillsWidth);
        final child = AbsChild(spec: spec, child: w);
        final z = int.tryParse((k.css['z-index'] ?? '').trim()) ?? 0;
        if (z < 0 || (allPositioned && z == 0 && n.children.indexOf(k) < lastPositionedAt)) {
          below.add(child);
        } else if (z > 0) {
          above.add(MapEntry(z, child));
        } else {
          normal.add(child);
        }
      }
      above.sort((a, b) => a.key.compareTo(b.key));
      inner = AbsStack(children: [...below, if (hasFlow) inner, ...normal, ...above.map((e) => e.value)]);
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

  /// Whether a child paints in the positioned layer (position, transform or
  /// opacity make it a stacking context) instead of with plain in-flow content.
  bool _paintsAsPositioned(DcNode k) {
    if (k.isText) return false;
    final pos = k.css['position'] ?? 'static';
    if (pos == 'relative' || pos == 'sticky') return true;
    final tr = k.css['transform'];
    if (tr != null && tr != 'none') return true;
    final op = double.tryParse(k.css['opacity'] ?? '');
    return op != null && op < 1;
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
      body: _col(body, fill: bw && fw),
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
        if ((wPx != null || (maxW != null && wDim == null)) && env.fw && env.bw) {
          final mm = css['margin'] ?? '';
          w = AlignX(
            x: mm.contains('auto') || css['align-self'] == 'center'
                ? 0
                : (css['align-self'] == 'flex-end' || css['align-self'] == 'end')
                    ? 1
                    : -1,
            child: w,
          );
        }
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
      if (wDim != null && wDim.hasPct && env.bw && !env.pw) {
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
    }

    // transform / opacity / filter
    final ts = TransformSpec.parse(css['transform'], css['transform-origin']);
    if (ts != null) {
      if (ts.isHidden) {
        w = Opacity(opacity: 0, child: w);
      } else {
        final slide = RegExp(r'^translateX\((-?[\d.]+)px\)$').firstMatch((css['transform'] ?? '').trim());
        if (slide != null && (css['transition'] ?? '').startsWith('transform')) {
          // a CSS `transition: transform` on a slide track: glide to the new offset
          w = TweenAnimationBuilder<double>(
            tween: Tween<double>(end: double.parse(slide.group(1)!)),
            duration: const Duration(milliseconds: 600),
            curve: const Cubic(.2, .8, .2, 1),
            builder: (context, x, child) => Transform.translate(offset: Offset(x, 0), child: child),
            child: w,
          );
        } else {
          w = Transform(
            transform: ts.matrix,
            alignment: FractionalOffset(ts.originX, ts.originY),
            child: w,
          );
        }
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
    final motion = DcMotion.parse(css, w);
    if (motion != null) {
      w = motion;
    } else if (dcAnimationsOn) {
      final anim = DcAnimSpec.parse(css);
      if (anim != null) {
        w = DcAnim(
          key: ValueKey('${css['animation']}|${n.attrs['data-run'] ?? ''}'),
          runId: '${css['animation']}|${n.attrs['data-run'] ?? ''}|${identityHashCode(n)}',
          spec: anim,
          origin: dcOriginOf(css['transform-origin']),
          child: w,
        );
      }
    }

    // taps
    final href = n.attrs['href'];
    final isTapTag = n.tag == 'a' || n.tag == 'button' || n.tag == 'summary' || n.attrs.containsKey('data-tap');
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
          transform: (c) {
            var minW = c.minWidth;
            var maxW = c.maxWidth;
            var minH = c.minHeight;
            var maxH = c.maxHeight;
            if (widen && c.hasBoundedWidth) {
              minW = c.maxWidth + ex;
              maxW = c.maxWidth + ex;
            }
            final dy = nt + nb;
            if (dy != 0 && c.hasBoundedHeight) {
              minH = math.max(0.0, c.minHeight - dy);
              maxH = c.maxHeight - dy;
            }
            return BoxConstraints(minWidth: minW, maxWidth: maxW, minHeight: minH, maxHeight: maxH);
          },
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
  _Piece.text(String this.text, TextCtx this.ctx)
      : widget = null,
        onBaseline = false;
  _Piece.widget(Widget this.widget, {this.onBaseline = false})
      : text = null,
        ctx = null;

  String? text;
  final TextCtx? ctx;
  final Widget? widget;
  final bool onBaseline;
}

class _Track {
  const _Track({this.fr = 0, this.px = 0});
  final double fr;
  final double px;
}


/// One SVG <text> run (position, anchor and font in viewBox units).
class _SvgText {
  _SvgText(this.text, this.x, this.y, this.anchor, this.size, this.weight, this.color);

  final String text;
  final double x;
  final double y;
  final String anchor;
  final double size;
  final FontWeight weight;
  final Color color;

  static _SvgText? parse(String attrs, String text) {
    String? a(String n) => RegExp('(?:^|\\s)$n="([^"]*)"').firstMatch(attrs)?.group(1);
    final x = double.tryParse(a('x') ?? '0') ?? 0;
    final y = double.tryParse(a('y') ?? '0') ?? 0;
    final size = double.tryParse(a('font-size') ?? '') ?? 16;
    final w = int.tryParse(a('font-weight') ?? '') ?? 400;
    final fill = parseColor(a('fill') ?? '#000000') ?? const Color(0xFF000000);
    final t = text.trim();
    if (t.isEmpty) return null;
    return _SvgText(t, x, y, a('text-anchor') ?? 'start', size, FontWeight.values[((w ~/ 100) - 1).clamp(0, 8)], fill);
  }
}

class _SvgTextPainter extends CustomPainter {
  _SvgTextPainter(this.texts, this.vbW, this.vbH);

  final List<_SvgText> texts;
  final double vbW;
  final double vbH;

  @override
  void paint(Canvas canvas, Size size) {
    // flutter_svg draws with BoxFit.contain, centred
    final k = math.min(size.width / vbW, size.height / vbH);
    final dx = (size.width - vbW * k) / 2;
    final dy = (size.height - vbH * k) / 2;
    for (final t in texts) {
      final tp = TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: t.size * k, fontWeight: t.weight, color: t.color, height: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      final left = switch (t.anchor) {
        'middle' => t.x * k - tp.width / 2,
        'end' => t.x * k - tp.width,
        _ => t.x * k,
      };
      tp.paint(canvas, Offset(dx + left, dy + t.y * k - base));
    }
  }

  @override
  bool shouldRepaint(_SvgTextPainter old) => old.texts != texts || old.vbW != vbW || old.vbH != vbH;
}


/// The dots that follow a full-width carousel (the next element: as many empty
/// spans as there are slides, the first styled as the current one).
List<DcNode>? _pagerDots(DcNode scroller) {
  final p = scroller.parent;
  if (p == null) return null;
  final slides = scroller.children.where((k) => !k.isText).length;
  final sib = p.children.where((k) => !k.isText).toList();
  final i = sib.indexOf(scroller);
  if (i < 0 || i + 1 >= sib.length) return null;
  final dots = sib[i + 1].children.where((k) => !k.isText).toList();
  if (dots.length != slides || dots.length < 2) return null;
  if (dots.any((d) => d.tag != 'span' || d.children.any((c) => !c.isText || c.text!.trim().isNotEmpty))) return null;
  _dotStyles[dots.first] ??= (Map.of(dots[0].css), Map.of(dots[1].css));
  return dots;
}

final Expando<(Map<String, String>, Map<String, String>)> _dotStyles = Expando('pager dots');

bool _setDots(List<DcNode> dots, int page) {
  final st = _dotStyles[dots.first];
  if (st == null) return false;
  if (dots[page].css['data-on'] == 'y') return false;
  for (var i = 0; i < dots.length; i++) {
    dots[i].css
      ..clear()
      ..addAll(i == page ? st.$1 : st.$2);
    if (i == page) dots[i].css['data-on'] = 'y';
  }
  return true;
}


/// An SVG drawn the way design screens draw theirs (with its <text> runs),
/// for the native screens.
Widget dcSvg(String svg, {double? width, double? height}) {
  final texts = <_SvgText>[];
  final stripped = svg.replaceAllMapped(RegExp(r'<text\b([^>]*)>([^<]*)</text>'), (m) {
    final t = _SvgText.parse(m.group(1)!, m.group(2)!);
    if (t != null) texts.add(t);
    return '';
  });
  final pic = SvgPicture.string(stripped, width: width, height: height, fit: BoxFit.contain);
  if (texts.isEmpty) return pic;
  final vb = RegExp(r'viewBox="([^"]*)"').firstMatch(svg)?.group(1)?.split(RegExp(r'[ ,]+')).map(double.tryParse).toList();
  final vbW = vb != null && vb.length == 4 ? vb[2] : width;
  final vbH = vb != null && vb.length == 4 ? vb[3] : height;
  if (vbW == null || vbH == null) return pic;
  return Stack(clipBehavior: Clip.none, children: [
    pic,
    Positioned.fill(child: CustomPaint(painter: _SvgTextPainter(texts, vbW, vbH))),
  ]);
}
