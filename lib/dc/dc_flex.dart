import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';

/// CSS flexbox as the designs use it. Unlike Flutter's own Row and Column it
/// follows the CSS rules: items shrink towards their minimum content when the
/// line is too full, `flex: 1` shares what is left, and content that is bigger
/// than the box simply overflows instead of raising an error.

enum FlexJustify { start, center, end, between, around, evenly }

enum FlexAlign { start, center, end, stretch, baseline }

class CssFlexData extends ContainerBoxParentData<RenderBox> {
  double grow = 0;
  double shrink = 1;
  bool basisZero = false;
  double basisPct = -1;
  bool minZero = false;
  bool autoStart = false;
  bool autoEnd = false;
  FlexAlign? alignSelf;
}

class CssItem extends ParentDataWidget<CssFlexData> {
  const CssItem({
    super.key,
    this.grow = 0,
    this.shrink = 1,
    this.basisZero = false,
    this.basisPct = -1,
    this.minZero = false,
    this.autoStart = false,
    this.autoEnd = false,
    this.alignSelf,
    required super.child,
  });

  final double grow;
  final double shrink;
  final bool basisZero;
  final double basisPct;
  final bool minZero;
  final bool autoStart;
  final bool autoEnd;
  final FlexAlign? alignSelf;

  @override
  void applyParentData(RenderObject renderObject) {
    final pd = renderObject.parentData! as CssFlexData;
    var dirty = false;
    void set<T>(T current, T value, void Function() apply) {
      if (current != value) {
        apply();
        dirty = true;
      }
    }

    set(pd.grow, grow, () => pd.grow = grow);
    set(pd.shrink, shrink, () => pd.shrink = shrink);
    set(pd.basisZero, basisZero, () => pd.basisZero = basisZero);
    set(pd.basisPct, basisPct, () => pd.basisPct = basisPct);
    set(pd.minZero, minZero, () => pd.minZero = minZero);
    set(pd.autoStart, autoStart, () => pd.autoStart = autoStart);
    set(pd.autoEnd, autoEnd, () => pd.autoEnd = autoEnd);
    set<FlexAlign?>(pd.alignSelf, alignSelf, () => pd.alignSelf = alignSelf);
    if (dirty) {
      final target = renderObject.parent;
      if (target is RenderObject) target.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => CssFlex;
}

/// Width that `flex-basis: 100%` items inside a horizontal scroller refer to.
class ViewportWidth extends InheritedWidget {
  const ViewportWidth({super.key, required this.width, required super.child});

  final double width;

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ViewportWidth>()?.width;

  @override
  bool updateShouldNotify(ViewportWidth oldWidget) => width != oldWidget.width;
}

class CssFlex extends MultiChildRenderObjectWidget {
  const CssFlex({
    super.key,
    required this.horizontal,
    this.gap = 0,
    this.justify = FlexJustify.start,
    this.align = FlexAlign.stretch,
    this.fillMain = false,
    this.fillCross = false,
    required super.children,
  });

  final bool horizontal;
  final double gap;
  final FlexJustify justify;
  final FlexAlign align;
  final bool fillMain;
  final bool fillCross;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderCssFlex(
        horizontal: horizontal,
        gap: gap,
        justify: justify,
        align: align,
        fillMain: fillMain,
        fillCross: fillCross,
        percentBase: ViewportWidth.maybeOf(context),
      );

  @override
  void updateRenderObject(BuildContext context, covariant RenderCssFlex renderObject) {
    renderObject
      ..horizontal = horizontal
      ..gap = gap
      ..justify = justify
      ..align = align
      ..fillMain = fillMain
      ..fillCross = fillCross
      ..percentBase = ViewportWidth.maybeOf(context);
  }
}

class RenderCssFlex extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, CssFlexData>,
        RenderBoxContainerDefaultsMixin<RenderBox, CssFlexData> {
  RenderCssFlex({
    required bool horizontal,
    required double gap,
    required FlexJustify justify,
    required FlexAlign align,
    required bool fillMain,
    required bool fillCross,
    double? percentBase,
  })  : _horizontal = horizontal,
        _gap = gap,
        _justify = justify,
        _align = align,
        _fillMain = fillMain,
        _fillCross = fillCross,
        _percentBase = percentBase;

  bool _horizontal;
  double _gap;
  FlexJustify _justify;
  FlexAlign _align;
  bool _fillMain;
  bool _fillCross;
  double? _percentBase;

  set horizontal(bool v) {
    if (_horizontal == v) return;
    _horizontal = v;
    markNeedsLayout();
  }

  set gap(double v) {
    if (_gap == v) return;
    _gap = v;
    markNeedsLayout();
  }

  set justify(FlexJustify v) {
    if (_justify == v) return;
    _justify = v;
    markNeedsLayout();
  }

  set align(FlexAlign v) {
    if (_align == v) return;
    _align = v;
    markNeedsLayout();
  }

  set fillMain(bool v) {
    if (_fillMain == v) return;
    _fillMain = v;
    markNeedsLayout();
  }

  set fillCross(bool v) {
    if (_fillCross == v) return;
    _fillCross = v;
    markNeedsLayout();
  }

  set percentBase(double? v) {
    if (_percentBase == v) return;
    _percentBase = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! CssFlexData) child.parentData = CssFlexData();
  }

  List<RenderBox> get _kids {
    final out = <RenderBox>[];
    var c = firstChild;
    while (c != null) {
      out.add(c);
      c = (c.parentData! as CssFlexData).nextSibling;
    }
    return out;
  }

  CssFlexData _pd(RenderBox c) => c.parentData! as CssFlexData;

  FlexAlign _alignOf(RenderBox c) => _pd(c).alignSelf ?? _align;

  // --- intrinsics ----------------------------------------------------------

  double _safe(double Function() f) {
    try {
      final v = f();
      return v.isFinite ? v : 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final kids = _kids;
    if (kids.isEmpty) return 0;
    if (_horizontal) {
      var sum = _gap * (kids.length - 1);
      for (final k in kids) {
        sum += _safe(() => k.getMinIntrinsicWidth(height));
      }
      return sum;
    }
    var m = 0.0;
    for (final k in kids) {
      m = math.max(m, _safe(() => k.getMinIntrinsicWidth(height)));
    }
    return m;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final kids = _kids;
    if (kids.isEmpty) return 0;
    if (_horizontal) {
      var sum = _gap * (kids.length - 1);
      for (final k in kids) {
        sum += _safe(() => k.getMaxIntrinsicWidth(height));
      }
      return sum;
    }
    var m = 0.0;
    for (final k in kids) {
      m = math.max(m, _safe(() => k.getMaxIntrinsicWidth(height)));
    }
    return m;
  }

  double _intrinsicHeight(double width, bool max) {
    final kids = _kids;
    if (kids.isEmpty) return 0;
    if (_horizontal) {
      var m = 0.0;
      for (final k in kids) {
        final w = math.min(width, _safe(() => k.getMaxIntrinsicWidth(double.infinity)));
        m = math.max(m, _safe(() => max ? k.getMaxIntrinsicHeight(w) : k.getMinIntrinsicHeight(w)));
      }
      return m;
    }
    var sum = _gap * (kids.length - 1);
    for (final k in kids) {
      sum += _safe(() => max ? k.getMaxIntrinsicHeight(width) : k.getMinIntrinsicHeight(width));
    }
    return sum;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width, false);

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width, true);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = _horizontal
        ? (_fillMain && constraints.hasBoundedWidth
            ? constraints.maxWidth
            : computeMaxIntrinsicWidth(double.infinity))
        : (_fillCross && constraints.hasBoundedWidth
            ? constraints.maxWidth
            : computeMaxIntrinsicWidth(double.infinity));
    final h = _intrinsicHeight(constraints.hasBoundedWidth ? math.min(w, constraints.maxWidth) : w, true);
    return constraints.constrain(Size(w, h));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  // --- layout ------------------------------------------------------------------

  @override
  void performLayout() {
    final kids = _kids;
    if (kids.isEmpty) {
      size = constraints.constrain(Size.zero);
      return;
    }
    if (_horizontal) {
      _layoutRow(kids);
    } else {
      _layoutColumn(kids);
    }
  }

  double _natural(RenderBox k, double Function(RenderBox) f, double fallback) {
    try {
      final v = f(k);
      if (v.isFinite) return v;
    } catch (_) {}
    return fallback;
  }

  void _layoutRow(List<RenderBox> kids) {
    final c = constraints;
    final n = kids.length;
    final maxW = c.maxWidth;
    final bounded = maxW.isFinite;
    final gaps = _gap * (n - 1);

    final base = List<double>.filled(n, 0);
    final minC = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final k = kids[i];
      final pd = _pd(k);
      final pbase = bounded ? maxW : _percentBase;
      if (pd.basisPct >= 0 && pbase != null) {
        base[i] = pd.basisPct * pbase;
      } else if (pd.basisZero) {
        base[i] = 0;
      } else {
        base[i] = _natural(k, (b) => b.getMaxIntrinsicWidth(double.infinity), 0);
      }
      minC[i] = pd.minZero || pd.basisZero ? 0 : math.min(base[i], _natural(k, (b) => b.getMinIntrinsicWidth(double.infinity), 0));
    }
    var total = gaps;
    for (final b in base) {
      total += b;
    }

    final sizes = List<double>.of(base);
    double? fillTo;
    if (_fillMain && bounded) {
      fillTo = maxW;
    } else if (c.minWidth > 0) {
      fillTo = c.minWidth;
    }
    if (fillTo != null && total < fillTo) {
      var growSum = 0.0;
      for (final k in kids) {
        growSum += _pd(k).grow;
      }
      if (growSum > 0) {
        // CSS keeps a growing item at least as wide as its min-content
        // (min-width: auto): such items are frozen there and the rest share
        // what is left.
        final minA = [
          for (final k in kids) _pd(k).minZero ? 0.0 : _natural(k, (b) => b.getMinIntrinsicWidth(double.infinity), 0),
        ];
        final frozen = List<bool>.filled(n, false);
        for (var it = 0; it < 4; it++) {
          var used = gaps;
          var gs = 0.0;
          for (var i = 0; i < n; i++) {
            if (frozen[i]) {
              used += sizes[i];
            } else {
              used += base[i];
              gs += _pd(kids[i]).grow;
            }
          }
          if (gs <= 0) break;
          final free = math.max(0.0, fillTo - used) * math.min(1.0, gs);
          var violated = false;
          for (var i = 0; i < n; i++) {
            if (frozen[i]) continue;
            sizes[i] = base[i] + free * _pd(kids[i]).grow / gs;
          }
          for (var i = 0; i < n; i++) {
            if (!frozen[i] && sizes[i] < minA[i] - 0.01) {
              sizes[i] = minA[i];
              frozen[i] = true;
              violated = true;
            }
          }
          if (!violated) break;
        }
      }
    } else if (bounded && total > maxW + 0.01) {
      var remaining = total - maxW;
      final active = <int>[
        for (var i = 0; i < n; i++)
          if (_pd(kids[i]).shrink > 0 && base[i] > 0) i,
      ];
      var guard = 0;
      while (active.isNotEmpty && remaining > 0.01 && guard++ < 6) {
        var sumScaled = 0.0;
        for (final i in active) {
          sumScaled += _pd(kids[i]).shrink * base[i];
        }
        if (sumScaled <= 0) break;
        final violators = <int>[];
        for (final i in active) {
          final t = base[i] - remaining * _pd(kids[i]).shrink * base[i] / sumScaled;
          if (t < minC[i]) violators.add(i);
        }
        if (violators.isEmpty) {
          for (final i in active) {
            sizes[i] = base[i] - remaining * _pd(kids[i]).shrink * base[i] / sumScaled;
          }
          break;
        }
        for (final i in violators) {
          sizes[i] = minC[i];
          remaining -= base[i] - minC[i];
          active.remove(i);
        }
      }
    }

    // First pass: natural cross size.
    final heights = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final w = math.max(0.0, sizes[i]);
      kids[i].layout(BoxConstraints(minWidth: w, maxWidth: w, minHeight: 0, maxHeight: double.infinity),
          parentUsesSize: true);
      heights[i] = kids[i].size.height;
    }
    var line = 0.0;
    var maxAscent = 0.0;
    var maxDescent = 0.0;
    var anyBaseline = false;
    final ascents = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      if (_alignOf(kids[i]) == FlexAlign.baseline) {
        final b = kids[i].getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true);
        ascents[i] = b ?? heights[i];
        maxAscent = math.max(maxAscent, ascents[i]);
        maxDescent = math.max(maxDescent, heights[i] - ascents[i]);
        anyBaseline = true;
      } else {
        line = math.max(line, heights[i]);
      }
    }
    if (anyBaseline) line = math.max(line, maxAscent + maxDescent);
    final crossSize = c.constrainHeight(line);

    // Stretch items to the line.
    for (var i = 0; i < n; i++) {
      if (_alignOf(kids[i]) == FlexAlign.stretch && (heights[i] - crossSize).abs() > 0.01) {
        final w = math.max(0.0, sizes[i]);
        kids[i].layout(BoxConstraints.tightFor(width: w, height: crossSize), parentUsesSize: true);
        heights[i] = kids[i].size.height;
      }
    }

    var used = gaps;
    for (var i = 0; i < n; i++) {
      used += kids[i].size.width;
    }
    final mainSize = (_fillMain && bounded) ? maxW : c.constrainWidth(used);
    _position(kids, mainSize, used, crossSize, (k) => k.size.width, (k) => k.size.height, ascents, maxAscent);
    size = Size(mainSize, crossSize);
  }

  void _layoutColumn(List<RenderBox> kids) {
    final c = constraints;
    final n = kids.length;
    final gaps = _gap * (n - 1);
    final fillCross = _fillCross && c.hasBoundedWidth;
    final crossMax = c.maxWidth;
    final measured = List<bool>.filled(n, false);
    final heights = List<double>.filled(n, 0);

    BoxConstraints forKid(RenderBox k, double crossW, bool tightCross, {double? tightH}) {
      final stretch = _alignOf(k) == FlexAlign.stretch;
      return BoxConstraints(
        minWidth: tightCross && stretch && crossW.isFinite ? crossW : 0,
        maxWidth: crossW,
        minHeight: tightH ?? 0,
        maxHeight: tightH ?? double.infinity,
      );
    }

    final growSum = _growSum(kids);
    var maxChildW = 0.0;
    for (var i = 0; i < n; i++) {
      final k = kids[i];
      final pd = _pd(k);
      if (pd.basisZero && pd.grow > 0) continue;
      k.layout(forKid(k, crossMax, fillCross), parentUsesSize: true);
      measured[i] = true;
      heights[i] = k.size.height;
      maxChildW = math.max(maxChildW, k.size.width);
    }

    final cross = fillCross ? crossMax : c.constrainWidth(maxChildW);
    if (!fillCross) {
      // Shrink-to-fit: stretch the other items to the widest one.
      for (var i = 0; i < n; i++) {
        final k = kids[i];
        if (!measured[i]) continue;
        if (_alignOf(k) == FlexAlign.stretch && (k.size.width - cross).abs() > 0.01) {
          k.layout(forKid(k, cross, true), parentUsesSize: true);
          heights[i] = k.size.height;
        }
      }
    }

    var total = gaps;
    for (var i = 0; i < n; i++) {
      total += heights[i];
    }
    double? fillTo;
    if (c.minHeight > 0) {
      fillTo = c.minHeight;
    } else if (_fillMain && c.hasBoundedHeight) {
      fillTo = c.maxHeight;
    }
    final freeForGrow = fillTo != null ? math.max(0.0, fillTo - total) : 0.0;
    for (var i = 0; i < n; i++) {
      final k = kids[i];
      final pd = _pd(k);
      if (pd.grow <= 0) continue;
      final extra = growSum > 0 ? freeForGrow * math.min(1.0, growSum) * pd.grow / growSum : 0.0;
      final h = (measured[i] && !pd.basisZero ? heights[i] : 0.0) + extra;
      k.layout(forKid(k, cross, true, tightH: h), parentUsesSize: true);
      measured[i] = true;
      heights[i] = k.size.height;
    }
    for (var i = 0; i < n; i++) {
      if (!measured[i]) {
        kids[i].layout(forKid(kids[i], cross, true), parentUsesSize: true);
        heights[i] = kids[i].size.height;
      }
    }

    var used = gaps;
    for (var i = 0; i < n; i++) {
      used += heights[i];
    }
    final mainSize = (_fillMain && c.hasBoundedHeight) ? c.maxHeight : c.constrainHeight(used);
    final ascents = List<double>.filled(n, 0);
    _position(kids, mainSize, used, cross, (k) => k.size.height, (k) => k.size.width, ascents, 0);
    size = Size(cross, mainSize);
  }

  double _growSum(List<RenderBox> kids) {
    var s = 0.0;
    for (final k in kids) {
      s += _pd(k).grow;
    }
    return s;
  }

  void _position(
    List<RenderBox> kids,
    double mainSize,
    double used,
    double crossSize,
    double Function(RenderBox) mainOf,
    double Function(RenderBox) crossOf,
    List<double> ascents,
    double maxAscent,
  ) {
    final n = kids.length;
    var free = math.max(0.0, mainSize - used);
    var autos = 0;
    for (final k in kids) {
      final pd = _pd(k);
      if (pd.autoStart) autos++;
      if (pd.autoEnd) autos++;
    }
    var lead = 0.0;
    var between = 0.0;
    var autoShare = 0.0;
    if (autos > 0) {
      autoShare = free / autos;
    } else {
      switch (_justify) {
        case FlexJustify.start:
          break;
        case FlexJustify.center:
          lead = free / 2;
        case FlexJustify.end:
          lead = free;
        case FlexJustify.between:
          if (n > 1) between = free / (n - 1);
        case FlexJustify.around:
          between = free / n;
          lead = between / 2;
        case FlexJustify.evenly:
          between = free / (n + 1);
          lead = between;
      }
    }
    var pos = lead;
    for (var i = 0; i < n; i++) {
      final k = kids[i];
      final pd = _pd(k);
      if (pd.autoStart) pos += autoShare;
      final a = _alignOf(k);
      double cross;
      switch (a) {
        case FlexAlign.center:
          cross = (crossSize - crossOf(k)) / 2;
        case FlexAlign.end:
          cross = crossSize - crossOf(k);
        case FlexAlign.baseline:
          cross = _horizontal ? maxAscent - ascents[i] : 0;
        case FlexAlign.start:
        case FlexAlign.stretch:
          cross = 0;
      }
      pd.offset = _horizontal ? Offset(pos, cross) : Offset(cross, pos);
      pos += mainOf(k) + _gap + between;
      if (pd.autoEnd) pos += autoShare;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}
