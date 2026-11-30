import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'dc_bindings.dart' show dcDataVersion;
import 'dc_widgets.dart' show dcDisableBackdrop;

/// The native parts around a design screen: a frosted compact bar that fades
/// in with the screen's title once its own header scrolls away, iOS-style pull
/// to refresh, and a tap on the bar scrolls back to the top.
class DcChrome extends StatefulWidget {
  const DcChrome({
    super.key,
    required this.scroll,
    required this.top,
    required this.child,
    this.title,
    this.logo = false,
    this.canBack = false,
    this.refreshable = false,
  });

  final ScrollController scroll;
  final double top;
  final Widget child;
  final String? title;
  final bool logo;
  final bool canBack;
  final bool refreshable;

  @override
  State<DcChrome> createState() => _DcChromeState();
}

class _DcChromeState extends State<DcChrome> {
  final ValueNotifier<double> _offset = ValueNotifier(0);
  bool _dragging = false;
  bool _armed = false;
  bool _refreshing = false;
  Timer? _done;

  static const _pull = 72.0;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_moved);
  }

  @override
  void didUpdateWidget(DcChrome old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      old.scroll.removeListener(_moved);
      widget.scroll.addListener(_moved);
    }
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_moved);
    _done?.cancel();
    _offset.dispose();
    super.dispose();
  }

  void _moved() {
    if (!widget.scroll.hasClients) return;
    final px = widget.scroll.position.pixels;
    _offset.value = px;
    if (widget.refreshable && _dragging && !_refreshing) {
      final armed = -px >= _pull;
      if (armed && !_armed) HapticFeedback.selectionClick();
      _armed = armed;
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) _dragging = true;
    if (n is ScrollUpdateNotification && n.dragDetails == null && _dragging) _release();
    if (n is ScrollEndNotification) _release();
    return false;
  }

  void _release() {
    _dragging = false;
    if (!_armed || _refreshing) return;
    _armed = false;
    HapticFeedback.mediumImpact();
    setState(() => _refreshing = true);
    dcDataVersion.value++;
    _done = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _refreshing = false);
    });
  }

  void _toTop() {
    if (!widget.scroll.hasClients) return;
    widget.scroll.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final hasBar = widget.title != null || widget.logo;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        children: [
          Positioned.fill(child: widget.child),
          if (widget.refreshable)
            Positioned(
              top: widget.top + 6,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: ValueListenableBuilder<double>(
                  valueListenable: _offset,
                  builder: (context, px, _) {
                    final pulled = (-px).clamp(0.0, 200.0);
                    if (!_refreshing && pulled < 4) return const SizedBox(height: 28);
                    return SizedBox(
                      height: 28,
                      child: Center(
                        child: Transform.translate(
                          offset: Offset(0, _refreshing ? 8 : pulled / 2 - 14),
                          child: _refreshing
                              ? const CupertinoActivityIndicator(radius: 11)
                              : CupertinoActivityIndicator.partiallyRevealed(
                                  radius: 11,
                                  progress: (pulled / _pull).clamp(0.0, 1.0),
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          if (hasBar)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: widget.top + 48,
              child: ValueListenableBuilder<double>(
                valueListenable: _offset,
                builder: (context, px, child) {
                  final t = ((px - 48) / 28).clamp(0.0, 1.0);
                  if (t == 0) return const SizedBox.shrink();
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: const Color(0x00000000)),
                    child: Opacity(opacity: t, child: child),
                  );
                },
                child: _bar(context),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final title = widget.logo
        ? SvgPicture.asset('assets/brand/sarvamed-logo.svg', height: 22)
        : Text(
            widget.title!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: Color(0xFF10243E),
            ),
          );
    final body = Container(
      padding: EdgeInsets.only(top: widget.top),
      decoration: BoxDecoration(
        // the status-bar part is solid (nothing scrolls under it); the bar
        // itself is frosted glass over the content
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFFF7F9FC), Color(0xFFF7F9FC), Color(0xEBFAFBFD), Color(0xEBFAFBFD)],
          stops: [0, widget.top / (widget.top + 48), widget.top / (widget.top + 48), 1],
        ),
        border: const Border(bottom: BorderSide(color: Color(0x1A10243E), width: 0.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: widget.canBack
                ? CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).maybePop();
                    },
                    child: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF193A65), size: 22),
                  )
                : null,
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toTop,
              child: Center(child: title),
            ),
          ),
          const SizedBox(width: 56),
        ],
      ),
    );
    if (dcDisableBackdrop) return body;
    return ClipRect(
      child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24), child: body),
    );
  }
}
