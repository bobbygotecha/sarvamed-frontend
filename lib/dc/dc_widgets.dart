import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, HapticFeedback;

import 'css.dart';

// ---------------------------------------------------------------------------
// Painting a CSS box: shadows, backgrounds, inset shadows and borders.

class BoxPaintSpec {
  const BoxPaintSpec({
    required this.radii,
    this.bg,
    this.layers = const [],
    this.shadows = const [],
    this.top,
    this.right,
    this.bottom,
    this.left,
  });

  final Radii radii;
  final Color? bg;
  final List<GradLayer> layers;
  final List<ShadowSpec> shadows;
  final BorderSpec? top;
  final BorderSpec? right;
  final BorderSpec? bottom;
  final BorderSpec? left;

  bool get hasBorder => top != null || right != null || bottom != null || left != null;
  bool get hasOuterShadow => shadows.any((s) => !s.inset);
  bool get hasFill => bg != null || layers.isNotEmpty || shadows.any((s) => s.inset) || hasBorder;
}

class BoxPainter2 extends CustomPainter {
  const BoxPainter2(this.spec, {this.drawShadows = true, this.drawFill = true});

  final BoxPaintSpec spec;
  final bool drawShadows;
  final bool drawFill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rr = spec.radii.rrect(rect);

    if (drawShadows) {
      final outer = spec.shadows.where((s) => !s.inset).toList();
      if (outer.isNotEmpty) {
        canvas.save();
        final hole = Path.combine(
          PathOperation.difference,
          Path()..addRect(rect.inflate(400)),
          Path()..addRRect(rr),
        );
        canvas.clipPath(hole);
        for (final s in outer.reversed) {
          final r = rr.shift(Offset(s.dx, s.dy));
          final box = s.spread != 0 ? (s.spread > 0 ? r.inflate(s.spread) : r.deflate(-s.spread)) : r;
          final paint = Paint()..color = s.color;
          if (s.blur > 0) {
            paint.maskFilter = MaskFilter.blur(BlurStyle.normal, s.blur / 2);
          }
          canvas.drawRRect(box, paint);
        }
        canvas.restore();
      }
    }

    if (!drawFill) return;

    if (spec.bg != null) {
      canvas.drawRRect(rr, Paint()..color = spec.bg!);
    }
    for (final layer in spec.layers.reversed) {
      canvas.drawRRect(rr, Paint()..shader = layer.shader(rect));
    }

    for (final s in spec.shadows.where((s) => s.inset)) {
      canvas.save();
      canvas.clipRRect(rr);
      final inner = rr.shift(Offset(s.dx, s.dy));
      final hole = s.spread > 0 ? inner.deflate(s.spread) : inner.inflate(-s.spread);
      final path = Path.combine(
        PathOperation.difference,
        Path()..addRect(rect.inflate(400)),
        Path()..addRRect(hole),
      );
      final paint = Paint()..color = s.color;
      if (s.blur > 0) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, s.blur / 2);
      }
      canvas.drawPath(path, paint);
      canvas.restore();
    }

    _borders(canvas, rect, rr);
  }

  void _borders(Canvas canvas, Rect rect, RRect rr) {
    if (!spec.hasBorder) return;
    final t = spec.top;
    final r = spec.right;
    final b = spec.bottom;
    final l = spec.left;
    final uniform = t != null &&
        r != null &&
        b != null &&
        l != null &&
        t.width == r.width &&
        t.width == b.width &&
        t.width == l.width &&
        t.color == r.color &&
        t.color == b.color &&
        t.color == l.color &&
        t.dashed == r.dashed &&
        t.dashed == b.dashed &&
        t.dashed == l.dashed;
    if (uniform) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = t.width
        ..color = t.color;
      final path = Path()..addRRect(rr.deflate(t.width / 2));
      if (t.dashed) {
        _dash(canvas, path, paint, t.width * 3, t.width * 2);
      } else {
        canvas.drawPath(path, paint);
      }
      return;
    }
    canvas.save();
    canvas.clipRRect(rr);
    void side(BorderSpec? s, Offset a, Offset c, Rect fill) {
      if (s == null) return;
      final paint = Paint()..color = s.color;
      if (!s.dashed) {
        canvas.drawRect(fill, paint);
        return;
      }
      final p = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width;
      _dash(canvas, Path()..moveTo(a.dx, a.dy)..lineTo(c.dx, c.dy), p, s.width * 3, s.width * 2);
    }

    if (t != null) {
      side(t, Offset(0, t.width / 2), Offset(rect.width, t.width / 2),
          Rect.fromLTWH(0, 0, rect.width, t.width));
    }
    if (b != null) {
      side(b, Offset(0, rect.height - b.width / 2), Offset(rect.width, rect.height - b.width / 2),
          Rect.fromLTWH(0, rect.height - b.width, rect.width, b.width));
    }
    if (l != null) {
      side(l, Offset(l.width / 2, 0), Offset(l.width / 2, rect.height),
          Rect.fromLTWH(0, 0, l.width, rect.height));
    }
    if (r != null) {
      side(r, Offset(rect.width - r.width / 2, 0), Offset(rect.width - r.width / 2, rect.height),
          Rect.fromLTWH(rect.width - r.width, 0, r.width, rect.height));
    }
    canvas.restore();
  }

  void _dash(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant BoxPainter2 oldDelegate) => true;
}

class RadiiClipper extends CustomClipper<Path> {
  const RadiiClipper(this.radii);
  final Radii radii;

  @override
  Path getClip(Size size) => Path()..addRRect(radii.rrect(Offset.zero & size));

  @override
  bool shouldReclip(covariant RadiiClipper oldClipper) => true;
}

// ---------------------------------------------------------------------------
// Constraint adapter: lays the child out with transformed constraints and an
// optional offset. Covers percentage sizes, fill-width and negative margins.

class Adapt extends SingleChildRenderObjectWidget {
  const Adapt({
    super.key,
    required this.transform,
    this.offset = Offset.zero,
    this.delta = Size.zero,
    super.child,
  });

  final BoxConstraints Function(BoxConstraints) transform;
  final Offset offset;

  /// Added to the child's size to get this box's size (negative margins).
  final Size delta;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAdapt(transform, offset, delta);

  @override
  void updateRenderObject(BuildContext context, covariant _RenderAdapt renderObject) {
    renderObject
      ..transform = transform
      ..offset = offset
      ..delta = delta;
  }
}

class _RenderAdapt extends RenderShiftedBox {
  _RenderAdapt(this.transform, this.offset, this.delta, [RenderBox? child]) : super(child);

  BoxConstraints Function(BoxConstraints) transform;
  Offset offset;
  Size delta;

  Size _own(BoxConstraints constraints, Size childSize) => constraints.constrain(
        Size(math.max(0.0, childSize.width + delta.width), math.max(0.0, childSize.height + delta.height)),
      );

  double _w(double v) => math.max(0.0, v + delta.width);
  double _h(double v) => math.max(0.0, v + delta.height);

  @override
  double computeMinIntrinsicWidth(double height) => _w(child?.getMinIntrinsicWidth(height) ?? 0);

  @override
  double computeMaxIntrinsicWidth(double height) => _w(child?.getMaxIntrinsicWidth(height) ?? 0);

  @override
  double computeMinIntrinsicHeight(double width) => _h(child?.getMinIntrinsicHeight(width) ?? 0);

  @override
  double computeMaxIntrinsicHeight(double width) => _h(child?.getMaxIntrinsicHeight(width) ?? 0);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    return _own(constraints, c.getDryLayout(transform(constraints)));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(transform(constraints), parentUsesSize: true);
    size = _own(constraints, c.size);
    (c.parentData! as BoxParentData).offset = offset;
  }
}

/// Places a narrower child horizontally inside the width it is given (-1 left,
/// 0 centre, 1 right) without loosening the height, so a stretched flex item
/// keeps its tight height.
class AlignX extends SingleChildRenderObjectWidget {
  const AlignX({super.key, required this.x, super.child});

  final double x;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAlignX(x);

  @override
  void updateRenderObject(BuildContext context, covariant _RenderAlignX renderObject) {
    renderObject.x = x;
  }
}

class _RenderAlignX extends RenderShiftedBox {
  _RenderAlignX(this.x, [RenderBox? child]) : super(child);

  double x;

  BoxConstraints _inner(BoxConstraints c) =>
      BoxConstraints(maxWidth: c.maxWidth, minHeight: c.minHeight, maxHeight: c.maxHeight);

  Size _own(BoxConstraints c, Size childSize) =>
      c.constrain(Size(c.hasBoundedWidth ? c.maxWidth : childSize.width, childSize.height));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    return _own(constraints, c.getDryLayout(_inner(constraints)));
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(_inner(constraints), parentUsesSize: true);
    size = _own(constraints, c.size);
    (c.parentData! as BoxParentData).offset = Offset((size.width - c.size.width) * (x + 1) / 2, 0);
  }
}

// ---------------------------------------------------------------------------
// Absolute positioning. The first non-absolute child sizes the box; absolute
// children are placed against the finished size so percentages resolve.

class AbsSpec {
  const AbsSpec({
    this.left,
    this.right,
    this.top,
    this.bottom,
    this.width,
    this.height,
    this.mx = 0,
    this.my = 0,
  });

  final Dim? left;
  final Dim? right;
  final Dim? top;
  final Dim? bottom;
  final Dim? width;
  final Dim? height;
  final double mx;
  final double my;

  bool get fillsWidth => width != null || (left != null && right != null);
}

class _AbsParentData extends ContainerBoxParentData<RenderBox> {
  AbsSpec? spec;
}

class AbsChild extends ParentDataWidget<_AbsParentData> {
  const AbsChild({super.key, required this.spec, required super.child});

  final AbsSpec spec;

  @override
  void applyParentData(RenderObject renderObject) {
    final pd = renderObject.parentData! as _AbsParentData;
    pd.spec = spec;
    final target = renderObject.parent;
    if (target is RenderObject) target.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => AbsStack;
}

class AbsStack extends MultiChildRenderObjectWidget {
  const AbsStack({super.key, required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAbsStack();
}

class _RenderAbsStack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _AbsParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _AbsParentData> {
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _AbsParentData) child.parentData = _AbsParentData();
  }

  RenderBox? get _flow {
    var c = firstChild;
    while (c != null) {
      final pd = c.parentData! as _AbsParentData;
      if (pd.spec == null) return c;
      c = pd.nextSibling;
    }
    return null;
  }

  Size _empty(BoxConstraints c) => Size(
        c.hasBoundedWidth ? c.maxWidth : c.minWidth,
        c.hasBoundedHeight ? c.maxHeight : c.minHeight,
      );

  @override
  double computeMinIntrinsicWidth(double height) => _flow?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _flow?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => _flow?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) => _flow?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final f = _flow;
    if (f == null) return constraints.constrain(_empty(constraints));
    return constraints.constrain(f.getDryLayout(constraints));
  }

  @override
  void performLayout() {
    final f = _flow;
    if (f != null) {
      f.layout(constraints, parentUsesSize: true);
      size = constraints.constrain(f.size);
      (f.parentData! as _AbsParentData).offset = Offset.zero;
    } else {
      size = constraints.constrain(_empty(constraints));
    }
    var c = firstChild;
    while (c != null) {
      final pd = c.parentData! as _AbsParentData;
      final s = pd.spec;
      if (s != null) _layoutAbs(c, pd, s);
      c = pd.nextSibling;
    }
  }

  void _layoutAbs(RenderBox c, _AbsParentData pd, AbsSpec s) {
    final w0 = size.width;
    final h0 = size.height;
    final l = s.left?.resolve(w0);
    final r = s.right?.resolve(w0);
    final t = s.top?.resolve(h0);
    final b = s.bottom?.resolve(h0);
    var w = s.width?.resolve(w0);
    var h = s.height?.resolve(h0);
    if (w == null && l != null && r != null) w = math.max(0.0, w0 - l - r);
    if (h == null && t != null && b != null) h = math.max(0.0, h0 - t - b);
    final maxW = math.max(0.0, w0 - (l ?? 0) - (r ?? 0));
    final maxH = math.max(0.0, h0 - (t ?? 0) - (b ?? 0));
    final cons = BoxConstraints(
      minWidth: w ?? 0,
      maxWidth: w ?? maxW,
      minHeight: h ?? 0,
      maxHeight: h ?? maxH,
    );
    c.layout(cons, parentUsesSize: true);
    final x = l ?? (r != null ? w0 - r - c.size.width : 0.0);
    final y = t ?? (b != null ? h0 - b - c.size.height : 0.0);
    pd.offset = Offset(x + s.mx, y + s.my);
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

// ---------------------------------------------------------------------------
// Tap target with the designs' press feedback.

typedef DcTapHandler = void Function(BuildContext context);

class DcTap extends StatefulWidget {
  const DcTap({super.key, required this.child, this.onTap, this.press = false});

  final Widget child;
  final DcTapHandler? onTap;
  final bool press;

  @override
  State<DcTap> createState() => _DcTapState();
}

class _DcTapState extends State<DcTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap(context);
            },
      child: widget.press
          ? AnimatedScale(
              scale: _down ? 0.97 : 1,
              duration: const Duration(milliseconds: 120),
              child: widget.child,
            )
          // everything else answers a touch the iOS way: a quick dim
          : AnimatedOpacity(
              opacity: _down ? 0.62 : 1,
              duration: Duration(milliseconds: _down ? 60 : 160),
              child: widget.child,
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Form controls

class DcInput extends StatefulWidget {
  const DcInput({
    super.key,
    required this.type,
    required this.value,
    required this.placeholder,
    required this.style,
    required this.hintColor,
    this.maxLength,
    this.rows,
    this.checked = false,
    this.fieldKey,
    this.onText,
    this.numeric = false,
    this.autofocus = false,
  });

  final String type;
  final String value;
  final String placeholder;
  final TextStyle style;
  final Color hintColor;
  final int? maxLength;
  final int? rows;
  final bool checked;

  /// Where the text is published, for screens whose logic needs it.
  final String? fieldKey;
  final void Function(String text)? onText;
  final bool numeric;
  final bool autofocus;

  @override
  State<DcInput> createState() => _DcInputState();
}

class _DcInputState extends State<DcInput> {
  late final TextEditingController _c = TextEditingController(text: widget.value);
  late bool _checked = widget.checked;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      // asked for explicitly: Flutter's own autofocus is skipped when another field holds focus
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
    final k = widget.fieldKey;
    if (k != null) dcFieldText[k] = widget.value;
  }

  @override
  void dispose() {
    _focus.dispose();
    _c.dispose();
    super.dispose();
  }

  TextInputType get _kind {
    switch (widget.type) {
      case 'tel':
        return TextInputType.phone;
      case 'text' when widget.numeric:
        return TextInputType.number;
      case 'email':
        return TextInputType.emailAddress;
      case 'number':
        return TextInputType.number;
      default:
        return widget.rows != null ? TextInputType.multiline : TextInputType.text;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.type == 'checkbox') {
      return GestureDetector(
        onTap: () => setState(() => _checked = !_checked),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CustomPaint(painter: _CheckPainter(_checked)),
        ),
      );
    }
    final field = TextField(
      controller: _c,
      style: widget.style,
      keyboardType: _kind,
      focusNode: _focus,
      inputFormatters: widget.numeric || widget.type == 'tel' ? [FilteringTextInputFormatter.digitsOnly] : null,
      onChanged: (t) {
        final k = widget.fieldKey;
        if (k != null) dcFieldText[k] = t;
        widget.onText?.call(t);
      },
      maxLength: widget.maxLength,
      maxLines: widget.rows ?? 1,
      cursorColor: widget.style.color,
      decoration: InputDecoration.collapsed(
        hintText: widget.placeholder,
        hintStyle: widget.style.copyWith(color: widget.hintColor),
      ).copyWith(counterText: ''),
    );
    // CSS centres the text of a one-line input in its box.
    return widget.rows == null ? Align(alignment: Alignment.centerLeft, child: field) : field;
  }
}

class DcDetails extends StatefulWidget {
  const DcDetails({super.key, required this.summary, required this.body, this.initiallyOpen = false});

  final Widget summary;
  final Widget body;
  final bool initiallyOpen;

  @override
  State<DcDetails> createState() => _DcDetailsState();
}

class _DcDetailsState extends State<DcDetails> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _open = !_open),
          child: widget.summary,
        ),
        if (_open) widget.body,
      ],
    );
  }
}

/// Used by the renderer to blur what is behind a glass surface.
Widget dcBackdrop(double sigma, Widget child) => dcDisableBackdrop
    ? child
    : BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: child,
      );

/// Screen-shot tests cannot capture backdrop filters; they switch them off.
bool dcDisableBackdrop = false;


/// A native-looking checkbox: filled rounded square with a white tick, or an
/// outlined empty one. Drawn, not an icon font, so it never shows a tofu box.
class _CheckPainter extends CustomPainter {
  _CheckPainter(this.checked);

  final bool checked;

  @override
  void paint(Canvas canvas, Size size) {
    const navy = Color(0xFF193A65);
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4));
    if (checked) {
      canvas.drawRRect(r, Paint()..color = navy);
      final tick = Path()
        ..moveTo(size.width * 0.24, size.height * 0.52)
        ..lineTo(size.width * 0.43, size.height * 0.70)
        ..lineTo(size.width * 0.77, size.height * 0.30);
      canvas.drawPath(
        tick,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    } else {
      canvas.drawRRect(r.deflate(0.75), Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRRect(
        r.deflate(0.75),
        Paint()
          ..color = const Color(0xFF76839A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.checked != checked;
}


/// CSS `text-wrap: balance`: wrap to the narrowest width that keeps the same
/// number of lines, so the lines come out about equally long.
class BalancedText extends StatelessWidget {
  const BalancedText({super.key, required this.text, required this.strut, required this.align});

  final TextSpan text;
  final StrutStyle strut;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      Widget plain(double? w) {
        final rich = RichText(
          text: text,
          strutStyle: strut,
          textAlign: align,
          textScaler: TextScaler.noScaling,
        );
        if (w == null) return rich;
        final alignment = switch (align) {
          TextAlign.center => Alignment.topCenter,
          TextAlign.right || TextAlign.end => Alignment.topRight,
          _ => Alignment.topLeft,
        };
        return Align(alignment: alignment, heightFactor: 1, child: SizedBox(width: w, child: rich));
      }

      if (!cons.hasBoundedWidth) return plain(null);
      int lines(double w) {
        final tp = TextPainter(
          text: text,
          strutStyle: strut,
          textAlign: align,
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.noScaling,
        )..layout(maxWidth: w);
        final n = tp.computeLineMetrics().length;
        tp.dispose();
        return n;
      }

      final full = cons.maxWidth;
      final n = lines(full);
      if (n < 2 || n > 6) return plain(null);
      var lo = 0.0;
      var hi = full;
      for (var i = 0; i < 14; i++) {
        final mid = (lo + hi) / 2;
        if (lines(mid) <= n) {
          hi = mid;
        } else {
          lo = mid;
        }
      }
      return plain(hi.ceilToDouble().clamp(0.0, full).toDouble());
    });
  }
}

/// Text typed into inputs that publish it (see [DcInput.fieldKey]).
final Map<String, String> dcFieldText = <String, String>{};

/// Fits a fixed (non-scrolling) design into a screen shorter than the one it
/// was drawn for: when its content needs more height than there is, the whole
/// design is laid out a little wider and scaled down evenly, so nothing is
/// cut off and its composition stays as drawn.
class DcFit extends SingleChildRenderObjectWidget {
  const DcFit({super.key, super.child, this.minScale = 0.82, this.designHeight = 844});

  final double minScale;
  final double designHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderDcFit(minScale, designHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderDcFit renderObject) {
    renderObject
      ..minScale = minScale
      ..designHeight = designHeight;
  }
}

class _RenderDcFit extends RenderProxyBox {
  _RenderDcFit(this.minScale, this.designHeight);

  double minScale;
  double designHeight;
  double _s = 1;

  Matrix4 get _m => Matrix4.diagonal3Values(_s, _s, 1);

  @override
  void performLayout() {
    final c = child;
    if (c == null || !constraints.hasBoundedHeight || !constraints.hasBoundedWidth) {
      _s = 1;
      if (c != null) {
        c.layout(constraints, parentUsesSize: true);
        size = c.size;
      } else {
        size = constraints.smallest;
      }
      return;
    }
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    var s = 1.0;
    // at least the height it was drawn at: bottom-anchored parts of a fixed
    // design are placed against that height, whatever its flow content needs
    final need = math.max(designHeight, c.getMinIntrinsicHeight(w));
    if (need > h + 1) {
      s = h / need;
      final need2 = math.max(designHeight, c.getMinIntrinsicHeight(w / s));
      if (need2 > 0) s = math.min(1.0, h / need2);
      s = math.max(s, minScale);
    }
    _s = s;
    c.layout(BoxConstraints.tight(Size(w / s, h / s)));
    size = Size(w, h);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    if (_s == 1) {
      context.paintChild(c, offset);
    } else {
      context.pushTransform(needsCompositing, offset, _m, (ctx, o) => ctx.paintChild(c, o));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null) return false;
    return result.addWithPaintTransform(
      transform: _m,
      position: position,
      hitTest: (r, p) => c.hitTest(r, position: p),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_m);
  }
}
