import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Every modal in the app is the iOS page sheet (the same one the contacts
/// list uses): it rises over the screen, which shrinks back behind it; the
/// sheet follows the finger and closes on a swipe down. [full] is kept for
/// existing callers and no longer changes anything.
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
  // Every sheet is the iOS page sheet: the screen behind shrinks back, the
  // sheet follows the finger and closes on a swipe down.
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
