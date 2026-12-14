import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

/// The number and phone keyboards on iOS have no return key, so there is no
/// way to put them away. Like the bar apps attach to the keyboard, this shows
/// a thin frosted strip with "Done" right above the keyboard while a number
/// field is being typed in, and tells the pages the keyboard is that much
/// taller so sheets and buttons sit above it.
class KeyboardDone extends StatefulWidget {
  const KeyboardDone({super.key, required this.child});
  final Widget child;

  static const height = 44.0;

  @override
  State<KeyboardDone> createState() => _KeyboardDoneState();
}

class _KeyboardDoneState extends State<KeyboardDone> {
  bool _numeric = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_check);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_check);
    super.dispose();
  }

  void _check() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    final field = ctx?.findAncestorWidgetOfExactType<EditableText>();
    final i = field?.keyboardType.index;
    final numeric = i == TextInputType.number.index || i == TextInputType.phone.index;
    if (numeric != _numeric && mounted) setState(() => _numeric = numeric);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final kb = mq.viewInsets.bottom;
    final show = _numeric && kb > 0 && defaultTargetPlatform == TargetPlatform.iOS;
    // The tree keeps the same shape either way, so nothing below rebuilds
    // from scratch when the strip comes and goes.
    return Stack(textDirection: TextDirection.ltr, children: [
      Positioned.fill(
        child: MediaQuery(
          data: show ? mq.copyWith(viewInsets: mq.viewInsets.copyWith(bottom: kb + KeyboardDone.height)) : mq,
          child: widget.child,
        ),
      ),
      if (show) Positioned(
        left: 0,
        right: 0,
        bottom: kb,
        height: KeyboardDone.height,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F3F6).withValues(alpha: 0.86),
                  border: const Border(top: BorderSide(color: Color(0x1F000000), width: 0.5)),
                ),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 8),
                child: Tap(
                  scale: 0.94,
                  label: 'Done',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 1))],
                    ),
                    child: const T('Done', size: 15, w: 700, color: kSapphire),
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
