import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import 'footer_search.dart';
import 'kit.dart';
import 'search_flight.dart';

/// The search page's field, at the bottom like iOS 26 search: it opens
/// with the keyboard up and rides just above it, with a cross beside it
/// that closes the page. Use it as the page's `bottom`. When the page was
/// opened from the footer's search bar, that bar glides up into this place
/// with the keyboard (and back down on close); the field stays hidden
/// while it does.
///
/// On the iOS 26 footer the page opens under the footer instead, whose own
/// glass search bar is the field ([FooterSearch]): this then draws nothing
/// and keeps [controller] and the footer's words in step.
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
  bool _footer = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final footer = FooterSearchScope.of(context);
    if (footer && !_footer) {
      _footer = true;
      FooterSearch.instance.addListener(_fromFooter);
      widget.controller.addListener(_toFooter);
      // the page may start with words of its own
      FooterSearch.instance.type(widget.controller.text);
    }
  }

  // typed in the footer's field: into the page
  void _fromFooter() {
    final t = FooterSearch.instance.text;
    if (!FooterSearch.instance.isOpen || t == widget.controller.text) return;
    widget.controller.text = t;
    widget.onChanged(t);
  }

  // set by the page (a suggestion tapped): into the footer's field
  void _toFooter() => FooterSearch.instance.type(widget.controller.text);

  @override
  void dispose() {
    if (_footer) {
      FooterSearch.instance.removeListener(_fromFooter);
      widget.controller.removeListener(_toFooter);
    }
    super.dispose();
  }

  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    if (_footer) return const SizedBox.shrink();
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
