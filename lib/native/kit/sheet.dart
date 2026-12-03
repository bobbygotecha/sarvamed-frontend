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

class _GlassSheet extends StatefulWidget {
  const _GlassSheet({required this.route});
  final _GlassSheetRoute route;

  @override
  State<_GlassSheet> createState() => _GlassSheetState();
}

class _GlassSheetState extends State<_GlassSheet> {
  final _sc = ScrollController();
  final _drag = ValueNotifier<double>(0);
  double _h = 1;

  @override
  void dispose() {
    _sc.dispose();
    _drag.dispose();
    super.dispose();
  }

  void _end(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (_drag.value > _h * 0.3 || v > 700) {
      Navigator.of(context).pop();
    } else {
      _drag.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final anim = widget.route.animation!;
    final rise = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    const radius = BorderRadius.all(Radius.circular(34));
    return Stack(children: [
      // the page behind: blurred and dimmed as the sheet rises
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).maybePop(),
          child: AnimatedBuilder(
            animation: rise,
            builder: (_, __) {
              final t = rise.value.clamp(0.0, 1.0);
              return BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 14 * t, sigmaY: 14 * t),
                child: ColoredBox(color: Color.lerp(Colors.transparent, const Color(0x3310243E), t)!),
              );
            },
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, mq.padding.top + 24, 8, math.max(8.0, mq.padding.bottom - 10) + mq.viewInsets.bottom),
          child: AnimatedBuilder(
            animation: Listenable.merge([rise, _drag]),
            builder: (_, child) => Transform.translate(
              offset: Offset(0, (1 - rise.value) * (_h + 40) + _drag.value),
              child: child,
            ),
            child: GestureDetector(
              onVerticalDragUpdate: (d) => _drag.value = (_drag.value + d.delta.dy).clamp(0.0, double.infinity),
              onVerticalDragEnd: _end,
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
    ]);
  }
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
