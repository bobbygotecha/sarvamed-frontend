import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import 'kit.dart';
import 'search_flight.dart';

/// The search page's field, at the bottom like iOS 26 search: it opens
/// with the keyboard up and rides just above it, with a cross beside it
/// that closes the page. Use it as the page's `bottom`. When the page was
/// opened from the footer's search bar, that bar glides up into this place
/// with the keyboard (and back down on close); the field stays hidden
/// while it does.
class SearchHeader extends StatefulWidget {
  const SearchHeader({super.key, required this.controller, required this.hint, required this.onChanged, this.autofocus = true});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;


  @override
  State<SearchHeader> createState() => _SearchHeaderState();
}

class _SearchHeaderState extends State<SearchHeader> {
  final _field = GlobalKey();

  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final flight = SearchFlightScope.of(context);
    if (flight != null) {
      // Tell the flight where this field is, so the bar lands exactly here.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        final box = _field.currentContext?.findRenderObject() as RenderBox?;
        if (box != null && box.attached) flight.target.value = box.localToGlobal(Offset.zero) & box.size;
      });
    }
    final field = LiquidGlass(
      key: _field,
      height: 52,
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
      child: Row(children: [
        const Sv('k058f30', size: 19, color: kSub),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            scrollPadding: kFieldScrollPadding,
            controller: widget.controller,
            autofocus: widget.autofocus,
            onChanged: (v) {
              setState(() {});
              widget.onChanged(v);
            },
            textInputAction: TextInputAction.search,
            style: ts(size: 16),
            cursorColor: kSapphire,
            decoration: InputDecoration.collapsed(hintText: tr(widget.hint), hintStyle: ts(size: 16, color: kMuted)),
          ),
        ),
        if (widget.controller.text.isNotEmpty)
          Tap(
            scale: 0.88,
            label: 'Clear search',
            onTap: () {
              HapticFeedback.selectionClick();
              widget.controller.clear();
              setState(() {});
              widget.onChanged('');
            },
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Container(
                width: 30,
                height: 30,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: kBlueTint),
                child: const Center(child: Sv('kbc0e00', size: 14, color: kBody)),
              ),
            ),
          ),
      ]),
    );
    final kb = MediaQuery.viewInsetsOf(context).bottom > 0;
    return FloatingFooter(
      child: Padding(
      padding: EdgeInsets.fromLTRB(16, 18, 16, kb ? 10 : MediaQuery.paddingOf(context).bottom + 10),
      child: Row(children: [
        Expanded(
          child: flight == null
              ? field
              : AnimatedBuilder(
                  animation: flight.animation,
                  builder: (_, child) => Opacity(opacity: flight.animation.status == AnimationStatus.completed ? 1 : 0, child: child),
                  child: field,
                ),
        ),
        const SizedBox(width: 10),
        Tap(
          scale: 0.88,
          label: 'Close search',
          onTap: _close,
          child: const LiquidGlass(
            width: 52,
            height: 52,
            shape: BoxShape.circle,
            child: Icon(Icons.close_rounded, size: 22, color: kInk),
          ),
        ),
      ]),
      ),
    );
  }
}
