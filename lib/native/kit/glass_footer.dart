import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/i18n.dart';
import '../../core/icons/sm_icon.dart';
import 'footer_search.dart';
import 'nav_bar.dart';
import 'tokens.dart';

/// The footer on iOS 26 and later, drawn by iOS on Apple's real Liquid
/// Glass (`GlassFooter.swift` in the uikit_tab_bar package): the glass
/// search bar with scan at the end, and the tab icons below it with a navy
/// glass pill that flows to the open tab. The page fades into the
/// background underneath, as on the app's other footers.
///
/// Search is Apple's iOS 26 pattern: the search bar itself becomes the
/// field and rises with the keyboard, the tabs fold into a glass close
/// button, and the search page opens under the footer ([FooterSearch]).
class GlassFooter extends StatefulWidget {
  const GlassFooter({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.onSearch,
    required this.onScan,
    this.hint = 'Search medicines',
    this.scanLabel = 'Upload a prescription',
    this.showScan = true,
    this.onSwara,
    this.onDrag,
    this.onDragEnd,
  });

  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onSearch;
  final VoidCallback onScan;

  /// What the search bar searches on this tab ("Search orders").
  final String hint;
  final String scanLabel;
  final bool showScan;

  /// Opens Swara; her face sits at the end of the tab row when set.
  final VoidCallback? onSwara;

  /// The pill is being dragged: its place in tabs (fractional).
  final ValueChanged<double>? onDrag;

  /// The drag ended over this tab (-1: none).
  final ValueChanged<int>? onDragEnd;

  /// Where the search bar is on screen, for the flight into the search page.
  static Rect searchRect(Size screen, double bottomInset) {
    final top = screen.height - heightFor(bottomInset) + 8;
    return Rect.fromLTWH(16, top, screen.width - 32, 58);
  }

  /// Its height above the bottom safe area's share; see [heightFor].
  static double heightFor(double bottomInset) => 8 + 58 + 12 + 52 + math.max(bottomInset - 12, 6);

  @override
  State<GlassFooter> createState() => _GlassFooterState();
}

const _ink = Color(0xFF33445C);
const _muted = Color(0xFF7A8BA3);
const _searchSvg =
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/></svg>';
const _scanSvg =
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M7 12h10"/></svg>';

/// Draws an SVG in [color] to PNG bytes at 3x, for the native view.
Future<Uint8List?> svgPng(String svg, Color color, double size) async {
  final info = await vg.loadPicture(SvgStringLoader(svg, theme: SvgTheme(currentColor: color)), null);
  const scale = 3.0;
  final px = (size * scale).round();
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..scale(px / info.size.width, px / info.size.height)
    ..drawPicture(info.picture);
  info.picture.dispose();
  final image = recorder.endRecording().toImageSync(px, px);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List();
}

/// Swara's round face for the native button: the mascot on a soft white
/// disc with a white rim, 44 pt at 3x.
Future<Uint8List?> _swaraAvatar() async {
  try {
    final data = await rootBundle.load('assets/images/blobs/1a667929f10626ea018fb26116d3d21f.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final mascot = (await codec.getNextFrame()).image;
    const px = 132.0;
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    final disc = Rect.fromLTWH(0, 0, px, px);
    c.save();
    c.clipPath(Path()..addOval(disc));
    c.drawRect(
        disc,
        Paint()
          ..shader = ui.Gradient.radial(const Offset(px / 2, px * 0.3), px * 0.7, [Colors.white, const Color(0xFFE6EEFA)]));
    // The mascot drawn 1.6 times the disc, a little above centre, as in the app's avatar.
    const m = px * 1.6;
    final src = Rect.fromLTWH(0, 0, mascot.width.toDouble(), mascot.height.toDouble());
    c.drawImageRect(mascot, src, Rect.fromLTWH((px - m) / 2, (px - m) / 2 - px * 0.12, m, m), Paint()..filterQuality = FilterQuality.high);
    c.restore();
    c.drawOval(disc.deflate(3), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = const Color(0xE6FFFFFF));
    final image = recorder.endRecording().toImageSync(px.toInt(), px.toInt());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    mascot.dispose();
    return png?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

class _GlassFooterState extends State<GlassFooter> {
  Map<String, Object?>? _params;
  MethodChannel? _channel;

  // what the native field was last told, so its own typing isn't echoed
  bool _sentOpen = false;
  // the keyboard has been up during this search
  bool _kbSeen = false;
  String _sentText = '';

  @override
  void initState() {
    super.initState();
    _prepare();
    FooterSearch.instance.addListener(_searchChanged);
    FooterSearch.instance.blurs.addListener(_blur);
  }

  void _blur() => _channel?.invokeMethod('blur');

  void _searchChanged() {
    final f = FooterSearch.instance;
    final update = <String, Object?>{};
    if (f.isOpen != _sentOpen) update['searching'] = _sentOpen = f.isOpen;
    if (f.text != _sentText) update['query'] = _sentText = f.text;
    if (update.isNotEmpty) _channel?.invokeMethod('update', update);
    if (mounted) setState(() {}); // the footer rises with the keyboard while searching
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A page opened over the shell (a search result, say): the footer's field
    // lets the keyboard go, so it doesn't stay up over that page.
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (!current && FooterSearch.instance.isOpen) _channel?.invokeMethod('blur');
  }

  Future<void> _prepare() async {
    final idle = <Uint8List>[];
    final active = <Uint8List>[];
    final outline = <Uint8List>[];
    for (final item in widget.items) {
      idle.add((await svgPng(SmIcon.svgOf(item.icon, outline: item.outlineWhenIdle), _ink, 26))!);
      active.add((await svgPng(SmIcon.svgOf(item.selectedIcon ?? item.icon), Colors.white, 26))!);
      outline.add((await svgPng(SmIcon.svgOf(item.icon, outline: item.outlineWhenIdle), Colors.white, 26))!);
    }
    if (widget.onSwara != null) {
      final face = await _swaraAvatar();
      if (face != null) {
        idle.add(face);
        active.add(face);
        outline.add(face);
      }
    }
    final params = <String, Object?>{
      ..._texts(),
      'selected': widget.currentIndex,
      'idle': idle,
      'active': active,
      // white outlines: the pill's icon fills up from these into [active]
      'outline': outline,
      'searchImage': await svgPng(_searchSvg, _ink, 24),
      'scanImage': await svgPng(_scanSvg, _ink, 24),
      'tint': kNavy.toARGB32(),
      'ink': _ink.toARGB32(),
      'muted': _muted.toARGB32(),
      'bg': const Color(0xFFF3F6FA).toARGB32(),
      'fontAsset': 'assets/fonts/PlusJakartaSans-500.ttf',
    };
    if (mounted) setState(() => _params = params);
  }

  Map<String, Object?> _texts() => {
        'labels': [for (final i in widget.items) tr(i.label), if (widget.onSwara != null) tr('Ask Swara')],
        'actionIndex': widget.onSwara == null ? -1 : widget.items.length,
        'hint': tr(widget.hint),
        'searchLabel': tr(widget.hint),
        'scanLabel': tr(widget.scanLabel),
        'showScan': widget.showScan,
        'closeLabel': tr('Close search'),
        'clearLabel': tr('Clear search'),
      };

  void _created(int id) {
    final channel = MethodChannel('uikit_tab_bar/glass_footer_$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'search':
          HapticFeedback.selectionClick();
          // the native bar has already turned into the field
          _sentOpen = true;
          _sentText = '';
          widget.onSearch();
          // search went somewhere else (a page of its own): fold the field back
          if (!FooterSearch.instance.isOpen) {
            _sentOpen = false;
            _channel?.invokeMethod('update', {'searching': false});
          }
        case 'query':
          _sentText = call.arguments as String? ?? '';
          FooterSearch.instance.type(_sentText);
        case 'submit':
          break;
        case 'closeSearch':
          _sentOpen = false;
          _sentText = '';
          FooterSearch.instance.close();
        case 'scan':
          HapticFeedback.selectionClick();
          widget.onScan();
        case 'dragPos':
          widget.onDrag?.call((call.arguments as num).toDouble());
        case 'dragEnd':
          widget.onDragEnd?.call(call.arguments as int);
        case 'select':
          HapticFeedback.selectionClick();
          final i = call.arguments as int;
          if (i >= widget.items.length) {
            widget.onSwara?.call();
          } else {
            widget.onTap(i);
          }
      }
      return null;
    });
  }

  @override
  void didUpdateWidget(GlassFooter old) {
    super.didUpdateWidget(old);
    // Language changes rebuild the shell; the selection follows navigation.
    _channel?.invokeMethod('update', {..._texts(), 'selected': widget.currentIndex});
  }

  @override
  void dispose() {
    FooterSearch.instance.removeListener(_searchChanged);
    FooterSearch.instance.blurs.removeListener(_blur);
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    final height = GlassFooter.heightFor(inset);
    final params = _params;
    // While searching, the field (the footer's top row) sits just above the
    // keyboard, or with the keyboard away, just above the home bar; the tab
    // row, folded away, goes below it.
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    final fieldBottom = 12 + 52 + math.max(inset - 12, 6); // from the screen's bottom, at rest
    final searching = FooterSearch.instance.isOpen;
    if (!searching) _kbSeen = false;
    // (from the moment the keyboard reaches the field, where both ways agree)
    if (searching && kb + 8 >= fieldBottom) _kbSeen = true;
    // Until the keyboard has come up once, the bar stays where it was (it
    // rides up with the keyboard); after that it follows it down too, to
    // just above the home bar. Continuous either way: no jumps.
    final lift = !searching
        ? 0.0
        : _kbSeen
            ? math.max(kb + 8, inset + 4) - fieldBottom
            : math.max(0.0, kb + 8 - fieldBottom);
    return Transform.translate(
      offset: Offset(0, -lift),
      child: SizedBox(
      height: height,
      // The native view draws the fading blur and the glass over it.
      child: Stack(children: [
        Positioned.fill(
          child: Stack(children: [
        if (params != null)
          // The whole footer: the glass, and the fading blur behind it.
          Positioned.fill(
            child: UiKitView(
              viewType: 'uikit_tab_bar/glass_footer',
              creationParams: params,
              creationParamsCodec: const StandardMessageCodec(),
              onPlatformViewCreated: _created,
              gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
                Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
              },
            ),
          ),
          ]),
        ),
      ]),
      ),
    );
  }
}
