import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import 'kit.dart';
import 'search_flight.dart';

/// A glass search field that opens with the keyboard up, and a cross
/// beside it that closes the page. When the page was opened from the
/// footer's search bar, the field stays hidden while that bar flies up
/// into its place (and back down again on close).
class SearchHeader extends StatefulWidget {
  const SearchHeader({super.key, required this.controller, required this.hint, required this.onChanged, this.autofocus = true});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;

  static const height = 80.0;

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
      height: 48,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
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
            width: 44,
            height: 44,
            shape: BoxShape.circle,
            child: Icon(Icons.close_rounded, size: 22, color: kInk),
          ),
        ),
      ]),
    );
  }
}
