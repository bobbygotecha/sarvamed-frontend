import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/i18n.dart';
import '../../core/icons/sm_icon.dart';
import 'nav_bar.dart';
import 'tokens.dart';

/// The footer on iOS 26 and later, drawn by iOS on Apple's real Liquid
/// Glass (`GlassFooter.swift` in the uikit_tab_bar package): the glass
/// search bar with scan at the end, and the tab icons below it with a navy
/// glass pill that flows to the open tab. The page fades into the
/// background underneath, as on the app's other footers.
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
Future<Uint8List?> _png(String svg, Color color, double size) async {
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

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final idle = <Uint8List>[];
    final active = <Uint8List>[];
    for (final item in widget.items) {
      idle.add((await _png(SmIcon.svgOf(item.icon, outline: item.outlineWhenIdle), _ink, 26))!);
      active.add((await _png(SmIcon.svgOf(item.selectedIcon ?? item.icon), Colors.white, 26))!);
    }
    if (widget.onSwara != null) {
      final face = await _swaraAvatar();
      if (face != null) {
        idle.add(face);
        active.add(face);
      }
    }
    final params = <String, Object?>{
      ..._texts(),
      'selected': widget.currentIndex,
      'idle': idle,
      'active': active,
      'searchImage': await _png(_searchSvg, _ink, 24),
      'scanImage': await _png(_scanSvg, _ink, 24),
      'tint': kNavy.toARGB32(),
      'ink': _ink.toARGB32(),
      'muted': _muted.toARGB32(),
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
      };

  void _created(int id) {
    final channel = MethodChannel('uikit_tab_bar/glass_footer_$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'search':
          HapticFeedback.selectionClick();
          widget.onSearch();
        case 'scan':
          HapticFeedback.selectionClick();
          widget.onScan();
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
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    final height = GlassFooter.heightFor(inset);
    final params = _params;
    return SizedBox(
      height: height,
      // Only a light edge under the glass, like iOS's scroll edge effect:
      // the glass itself does the blurring and bending of the page, so
      // the page must reach it sharp.
      child: Stack(children: [
        const Positioned.fill(child: IgnorePointer(child: _EdgeEffect())),
        Positioned.fill(
          child: Stack(children: [
        if (params != null)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 8 + 58 + 12 + 52 + 10,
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
    );
  }
}

/// The soft edge where the page meets the footer: a slight blur growing
/// towards the bottom and a pale wash under the tab bar, much lighter than
/// the bottom bars elsewhere so the glass has a clear page to refract.
class _EdgeEffect extends StatelessWidget {
  const _EdgeEffect();

  @override
  Widget build(BuildContext context) => Stack(children: [
        Column(children: [
          const Spacer(flex: 5),
          for (final (flex, sigma) in const [(2, 0.6), (2, 1.4), (3, 2.6)])
            Expanded(
              flex: flex,
              child: ClipRect(
                child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma), child: const SizedBox.expand()),
              ),
            ),
        ]),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00F3F6FA), Color(0x00F3F6FA), Color(0x8CF3F6FA)],
              stops: [0, 0.45, 1],
            ),
          ),
          child: SizedBox.expand(),
        ),
      ]);
}
