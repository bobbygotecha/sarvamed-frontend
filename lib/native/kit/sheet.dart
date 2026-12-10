import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Every modal in the app is a sheet of frosted glass.
///
/// Most size to what they hold ([full] false): a card that floats up from
/// the bottom while the page behind blurs and dims, closed by dragging it
/// down, tapping outside or the close button. Long lists ([full] true, such
/// as contacts) open as an iOS page sheet nearly to the top, the screen
/// behind shrinking back.
///
/// The [builder] gets the sheet's scroll controller; give it to the body's
/// scroll view. Bodies that should size to their content use [SheetList]
/// (a plain ListView always fills the space it is given).
///
/// With [done], the header reads "Cancel · title · Done" (for pickers that
/// need a confirm); without it, a large title and a close button.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  String? title,
  String? subtitle,
  String? done,
  void Function(BuildContext)? onDone,
  Color? color,
  bool header = true,
  bool full = false,
  required Widget Function(BuildContext, ScrollController) builder,
}) {
  HapticFeedback.selectionClick();
  FocusManager.instance.primaryFocus?.unfocus();
  if (full) {
    return showCupertinoSheet<T>(
      context: context,
      scrollableBuilder: (c, sc) => _Frost(
        color: color,
        child: SheetFrame(
          title: header ? title : null,
          subtitle: subtitle,
          done: done,
          onDone: onDone,
          color: Colors.transparent,
          child: builder(c, sc),
        ),
      ),
    );
  }
  return Navigator.of(context, rootNavigator: true).push<T>(_GlassSheetRoute<T>(
    builder: (c, sc) => SheetFrame(
      title: header ? title : null,
      subtitle: subtitle,
      done: done,
      onDone: onDone,
      color: Colors.transparent,
      fit: true,
      child: builder(c, sc),
    ),
    color: color,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  ));
}

/// A sheet body that is as tall as its content (up to the sheet's limit),
/// then scrolls: use it in place of a ListView.
class SheetList extends StatelessWidget {
  const SheetList({super.key, required this.controller, required this.children, this.padding});
  final ScrollController controller;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: controller,
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
      );
}

/// Frosted glass: the page behind shows through, blurred and washed light.
class _Frost extends StatelessWidget {
  const _Frost({required this.child, this.color, this.radius});
  final Widget child;
  final Color? color;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final body = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: color ?? const Color(0xD9F2F4F8),
          border: radius == null ? null : Border.all(color: const Color(0xB3FFFFFF)),
        ),
        child: child,
      ),
    );
    return radius == null ? ClipRect(child: body) : ClipRRect(borderRadius: radius!, child: body);
  }
}

/// The sheet that fits its content: the page behind blurs and dims as it
/// rises; it follows a drag down and closes past a point or on a flick.
class _GlassSheetRoute<T> extends PopupRoute<T> {
  _GlassSheetRoute({required this.builder, this.color, required this.barrierLabel});
  final Widget Function(BuildContext, ScrollController) builder;
  final Color? color;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null; // the blur below is the barrier

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      _GlassSheet(route: this);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      child;
}

/// How much an open glass sheet covers the page (0 closed, 1 fully open),
/// so the native footer, which the page blur cannot reach, can fade with it.
final sheetCover = ValueNotifier<double>(0);
final _openSheets = <_GlassSheetState, double>{};

void _reportCover(_GlassSheetState s, double? v) {
  if (v == null) {
    _openSheets.remove(s);
  } else {
    _openSheets[s] = v;
  }
  final top = _openSheets.values.fold<double>(0, math.max);
  if (sheetCover.value != top) sheetCover.value = top;
}

class _GlassSheet extends StatefulWidget {
  const _GlassSheet({required this.route});
  final _GlassSheetRoute route;

  @override
  State<_GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends State<_GlassSheet> with SingleTickerProviderStateMixin {
  final _sc = ScrollController();

  /// How far the sheet is pulled down; springs back when let go.
  late final _drag = AnimationController.unbounded(vsync: this);
  double _h = 1;

  /// The page blur's strength: one curve both ways, so it stays while the
  /// sheet is still in view on the way out, and thins as the sheet is pulled.
  late final Animation<double> _veil = CurvedAnimation(parent: widget.route.animation!, curve: Curves.easeOutCubic);
  double get _cover => (_veil.value * (1 - (_drag.value / math.max(_h, 1)).clamp(0.0, 1.0))).clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _veil.addListener(_report);
    _drag.addListener(_report);
  }

  void _report() => _reportCover(this, _cover);

  @override
  void dispose() {
    _veil.removeListener(_report);
    // Not while the tree is being torn down: the footer listens to this.
    Future.microtask(() => _reportCover(this, null));
    _sc.dispose();
    _drag.dispose();
    super.dispose();
  }

  void _pull(double dy) {
    _drag.stop();
    _drag.value = math.max(0.0, _drag.value + dy);
  }

  void _release(double velocity) {
    if (_drag.value <= 0) return;
    if (_drag.value > _h * 0.25 || velocity > 700) {
      Navigator.of(context).maybePop();
    } else {
      _drag.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeOutBack);
    }
  }

  // Pulling down at the top of the content moves the whole sheet, as in iOS,
  // instead of bouncing the content inside it.
  bool _onScroll(ScrollNotification n) {
    if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      _pull(-n.overscroll);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null && _drag.value > 0 && (n.scrollDelta ?? 0) > 0) {
      // pushing back up while pulled down: the sheet goes up first
      _pull(-(n.scrollDelta ?? 0));
    } else if (n is ScrollEndNotification) {
      _release(n.dragDetails?.primaryVelocity ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final anim = widget.route.animation!;
    final rise = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    const radius = BorderRadius.all(Radius.circular(34));
    return Stack(children: [
      // the page behind: one fixed blur, faded in as the sheet rises (cheaper
      // and steadier than changing the blur's strength every frame)
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: AnimatedBuilder(
            animation: Listenable.merge([_veil, _drag]),
            builder: (_, child) => Opacity(opacity: _cover, child: child),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: const ColoredBox(color: Color(0x3310243E)),
            ),
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, mq.padding.top + 24, 8, math.max(8.0, mq.padding.bottom - 10) + mq.viewInsets.bottom),
          child: AnimatedBuilder(
            animation: Listenable.merge([rise, _drag]),
            // Below the screen by its own height (plus a little), whatever
            // that height is, from the very first frame: no jump while the
            // content is still being measured.
            builder: (_, child) => Transform.translate(
              offset: Offset(0, _drag.value),
              child: FractionalTranslation(translation: Offset(0, (1 - rise.value) * 1.12), child: child),
            ),
            child: GestureDetector(
              onVerticalDragUpdate: (d) => _pull(d.delta.dy),
              onVerticalDragEnd: (d) => _release(d.primaryVelocity ?? 0),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [BoxShadow(color: Color(0x2E10243E), blurRadius: 40, offset: Offset(0, 16))],
                ),
                child: _Frost(
                  color: widget.route.color,
                  radius: radius,
                  // the sheet already sits above the keyboard and home bar
                  child: MediaQuery.removeViewInsets(
                    context: context,
                    removeBottom: true,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeBottom: true,
                      removeTop: true,
                      child: ScrollConfiguration(
                        behavior: const _SheetScroll(),
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onScroll,
                          child: Builder(
                            builder: (c) => _Measure(onSize: (s) => _h = s.height, child: widget.route.builder(c, _sc)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Content inside a glass sheet stops at its top edge (no bounce), so a pull
/// down there moves the sheet.
class _SheetScroll extends ScrollBehavior {
  const _SheetScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics());

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}

/// Reports its child's size after layout.
class _Measure extends SingleChildRenderObjectWidget {
  const _Measure({required this.onSize, super.child});
  final void Function(Size) onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasure(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasure r) => r.onSize = onSize;
}

class _RenderMeasure extends RenderProxyBox {
  _RenderMeasure(this.onSize);
  void Function(Size) onSize;

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}

/// The inside of a sheet: grabber, header and body.
class SheetFrame extends StatelessWidget {
  const SheetFrame(
      {super.key, this.title, this.subtitle, this.done, this.onDone, this.color = kBg, this.fit = false, required this.child});
  final String? title;
  final String? subtitle;
  final String? done;
  final void Function(BuildContext)? onDone;
  final Color color;

  /// As tall as the content (the glass sheet), not the whole space.
  final bool fit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = title;
    return Material(
      color: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: fit ? MainAxisSize.min : MainAxisSize.max, children: [
        Center(
          child: Container(
            width: 36,
            height: 5,
            margin: const EdgeInsets.only(top: 6, bottom: 4),
            decoration: BoxDecoration(color: kInk10, borderRadius: BorderRadius.circular(3)),
          ),
        ),
        if (t != null && done != null)
          SizedBox(
            height: 48,
            child: Row(children: [
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                onPressed: () => Navigator.of(context).pop(),
                child: const T('Cancel', size: 16, color: kSub),
              ),
              Expanded(child: T(t, size: 17, w: 700, align: TextAlign.center, ellipsis: true)),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onDone?.call(context);
                },
                child: T(done!, size: 16, w: 800, color: kSapphire),
              ),
            ]),
          )
        else if (t != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(kPad, 8, 12, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(t, size: 24, w: 800, ls: -0.02),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    T(subtitle!, size: 14, lh: 1.4, color: kSub),
                  ],
                ]),
              ),
              const SizedBox(width: 12),
              SheetClose(onTap: () => Navigator.of(context).pop()),
            ]),
          ),
        if (fit) Flexible(child: child) else Expanded(child: child),
      ]),
    );
  }
}

/// The round × in a sheet's corner.
class SheetClose extends StatelessWidget {
  const SheetClose({super.key, required this.onTap, this.dark = false});
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tr('Close'),
        child: Tap(
          scale: 0.9,
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dark ? const Color(0x1FFFFFFF) : const Color(0x1410243E)),
            child: Icon(CupertinoIcons.xmark, size: 15, color: dark ? Colors.white : kSub),
          ),
        ),
      );
}

/// Bottom padding for a sheet body: the home indicator or the keyboard.
EdgeInsets sheetPad(BuildContext c, {double top = 4, double h = kPad}) => EdgeInsets.fromLTRB(
      h,
      top,
      h,
      24 + (MediaQuery.viewInsetsOf(c).bottom > 0 ? MediaQuery.viewInsetsOf(c).bottom : MediaQuery.paddingOf(c).bottom),
    );
