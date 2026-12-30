import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Every modal in the app is a sheet.
///
/// Most size to what they hold ([full] false): a panel that rises from the
/// bottom to fit its content while the page behind dims, follows the finger
/// and closes on a swipe down, a flick, a tap outside or the close button.
/// Long lists ([full] true, such as contacts) open as the iOS page sheet
/// nearly to the top, the screen behind shrinking back.
///
/// Neither sheet blurs: the footer is Apple's native glass, which the app's
/// blur cannot draw over.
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
      scrollableBuilder: (c, sc) => ColoredBox(
        color: color ?? _panel,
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
  return Navigator.of(context, rootNavigator: true).push<T>(_FitSheetRoute<T>(
    color: color ?? _panel,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    builder: (c, sc) => SheetFrame(
      title: header ? title : null,
      subtitle: subtitle,
      done: done,
      onDone: onDone,
      color: Colors.transparent,
      fit: true,
      child: builder(c, sc),
    ),
  ));
}

const _panel = Color(0xFFF2F4F8);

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

/// The sheet that fits its content.
///
/// Its position is the route's own animation: the sheet is moved by a
/// fraction of its own height, so it starts fully below the screen from the
/// first frame (nothing to measure first), and the dim behind is the route's
/// barrier, which fades with that same animation. A drag moves the
/// animation directly; on release it always settles open or closed, and only
/// then tells the navigator the drag is over.
class _FitSheetRoute<T> extends PopupRoute<T> {
  _FitSheetRoute({required this.builder, required this.color, required this.barrierLabel});
  final Widget Function(BuildContext, ScrollController) builder;
  final Color color;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => const Color(0x4D0B1A2E);

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);

  /// True from the first touch of a drag until the sheet has settled.
  bool _manual = false;

  /// How open the sheet is, 0 (gone) to 1 (fully up).
  double get _openness => controller?.value ?? 1;

  void _dragStart() {
    if (_manual || controller == null || !isCurrent) return;
    _manual = true;
    navigator?.didStartUserGesture();
  }

  void _dragBy(double dy, double height) {
    if (!_manual || controller == null || height <= 0) return;
    controller!.value = (controller!.value - dy / height).clamp(0.0, 1.0);
  }

  void _dragEnd(double velocity) {
    final c = controller;
    final nav = navigator;
    if (!_manual || c == null || nav == null) return;
    final close = velocity > 700 || (velocity > -700 && c.value < 0.6);
    if (close && isCurrent) {
      nav.pop();
      c.animateBack(0, duration: Duration(milliseconds: (300 * c.value).round().clamp(80, 300)), curve: Curves.easeOutCubic);
    } else {
      c.animateTo(1, duration: Duration(milliseconds: (420 * (1 - c.value)).round().clamp(80, 420)), curve: Curves.easeOutBack);
    }
    if (c.isAnimating) {
      void done(AnimationStatus s) {
        if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) {
          c.removeStatusListener(done);
          _finish();
        }
      }

      c.addStatusListener(done);
    } else {
      _finish();
    }
  }

  void _finish() {
    if (!_manual) return;
    _manual = false;
    navigator?.didStopUserGesture();
  }

  @override
  void dispose() {
    _finish();
    super.dispose();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
      _FitSheet(route: this);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      child;
}

class _FitSheet extends StatefulWidget {
  const _FitSheet({required this.route});
  final _FitSheetRoute route;

  @override
  State<_FitSheet> createState() => _FitSheetState();
}

class _FitSheetState extends State<_FitSheet> {
  final _sc = ScrollController();
  final _box = GlobalKey();

  // a gentle ease out on open, a quicker ease in on close
  static const _open = Cubic(0.2, 0.9, 0.25, 1);

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  double get _height => (_box.currentContext?.size?.height ?? 0) + 48;

  // Pulling down while the content is at its top moves the whole sheet, as
  // in iOS, instead of bouncing the content inside it.
  bool _onScroll(ScrollNotification n) {
    final r = widget.route;
    if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      r._dragStart();
      r._dragBy(-n.overscroll, _height);
    } else if (n is ScrollUpdateNotification && n.dragDetails != null && r._manual && r._openness < 1 && (n.scrollDelta ?? 0) > 0) {
      // pushing back up while pulled down: the sheet goes up first
      r._dragBy(-(n.scrollDelta ?? 0), _height);
    } else if (n is ScrollEndNotification && r._manual) {
      r._dragEnd(n.dragDetails?.primaryVelocity ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.route;
    final mq = MediaQuery.of(context);
    final anim = r.animation!;
    final curved = CurvedAnimation(parent: anim, curve: _open, reverseCurve: Curves.easeInCubic);
    final below = math.max(8.0, mq.padding.bottom - 10) + mq.viewInsets.bottom + 40; // gap + shadow
    const radius = BorderRadius.all(Radius.circular(34));
    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, mq.padding.top + 24, 8, math.max(8.0, mq.padding.bottom - 10) + mq.viewInsets.bottom),
        child: AnimatedBuilder(
          animation: curved,
          builder: (_, child) {
            final v = r._manual ? anim.value : curved.value;
            // move by the sheet's own height plus the gap below it, so it
            // starts fully off screen without measuring anything
            return Transform.translate(
              offset: Offset(0, (1 - v) * below),
              child: FractionalTranslation(translation: Offset(0, 1 - v), child: child),
            );
          },
          child: GestureDetector(
            onVerticalDragStart: (_) => r._dragStart(),
            onVerticalDragUpdate: (d) => r._dragBy(d.primaryDelta ?? 0, _height),
            onVerticalDragEnd: (d) => r._dragEnd(d.primaryVelocity ?? 0),
            onVerticalDragCancel: () => r._dragEnd(0),
            child: DecoratedBox(
              key: _box,
              decoration: BoxDecoration(
                color: r.color,
                borderRadius: radius,
                boxShadow: const [BoxShadow(color: Color(0x2410243E), blurRadius: 30, offset: Offset(0, 10))],
              ),
              child: ClipRRect(
                borderRadius: radius,
                // the sheet already sits above the keyboard and home bar
                // One MediaQuery with both removed: two nested ones that each
                // read this context put the keyboard back in the inner one,
                // so a form's button sat a keyboard's height above it and
                // squeezed the fields out of view.
                child: MediaQuery(
                  data: mq.removeViewInsets(removeBottom: true).removePadding(removeBottom: true, removeTop: true),
                  child: Builder(
                    builder: (_) => ScrollConfiguration(
                      behavior: const _SheetScroll(),
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: Builder(builder: (c) => r.builder(c, _sc)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Content inside a sheet stops at its top edge (no bounce), so a pull down
/// there moves the sheet.
class _SheetScroll extends ScrollBehavior {
  const _SheetScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics());

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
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
