import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// Every modal in the app opens as an iOS page sheet: it slides up nearly to
/// the top while the screen behind it shrinks back, and it closes by
/// dragging it down or with the close button.
///
/// The [builder] gets the sheet's scroll controller; give it to the body's
/// scroll view so dragging down at the top of the list closes the sheet.
///
/// With [done], the header reads "Cancel · title · Done" (for pickers that
/// need a confirm); without it, a large title and a close button.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  String? title,
  String? subtitle,
  String? done,
  void Function(BuildContext)? onDone,
  Color color = kBg,
  bool header = true,
  required Widget Function(BuildContext, ScrollController) builder,
}) {
  HapticFeedback.selectionClick();
  FocusManager.instance.primaryFocus?.unfocus();
  return showCupertinoSheet<T>(
    context: context,
    scrollableBuilder: (c, sc) => SheetFrame(
      title: header ? title : null,
      subtitle: subtitle,
      done: done,
      onDone: onDone,
      color: color,
      child: builder(c, sc),
    ),
  );
}

/// The inside of a sheet: grabber, header and body.
class SheetFrame extends StatelessWidget {
  const SheetFrame({super.key, this.title, this.subtitle, this.done, this.onDone, this.color = kBg, required this.child});
  final String? title;
  final String? subtitle;
  final String? done;
  final void Function(BuildContext)? onDone;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = title;
    return Material(
      color: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
        Expanded(child: child),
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
