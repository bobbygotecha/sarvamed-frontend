import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import 'footer_search.dart';
import 'glass_footer.dart' show svgPng;
import 'svgs_data.dart';

/// The top bar's buttons on Apple's Liquid Glass (iOS 26+), as in Apple's
/// own apps: one native strip above every page holds the open page's
/// buttons, and when the page changes they morph into the next page's with
/// Apple's glass morph while the pages slide underneath.
///
/// A page puts its buttons there with [GlassHeaderItems] (and leaves their
/// places empty in its own layout); pages that don't simply have none, and
/// the strip shows nothing over them.
///
/// Off on Android, older iPhones and in tests: pages draw their own buttons.
final bool glassHeaderOn = () {
  if (kIsWeb || !Platform.isIOS || Platform.environment.containsKey('FLUTTER_TEST')) return false;
  if (const bool.fromEnvironment('SARVAMED_NO_GLASS')) return false;
  final m = RegExp(r'(\d+)\.\d+').firstMatch(Platform.operatingSystemVersion);
  return (int.tryParse(m?.group(1) ?? '') ?? 0) >= 26;
}();

/// Apple's glass controls inside pages (buttons, switches, chips, segmented
/// control). Off: only the footer, search and top bar are Apple's; pages
/// draw their own controls, which move cleanly with page transitions.
final bool glassInPageOn = const bool.fromEnvironment('SARVAMED_GLASS_IN_PAGE') && glassHeaderOn;

/// Whether a button at [context] goes into the native bar: on iOS 26, and
/// on a page (inside a sheet or dialog it stays drawn by the app).
bool glassHeaderHere(BuildContext context) {
  if (!glassHeaderOn) return false;
  final r = ModalRoute.of(context);
  return r == null || !GlassHeaderObserver._overlay(r);
}

/// One button in the bar.
class HeaderButton {
  const HeaderButton(
      {required this.id, required this.label, required this.onTap, this.icon, this.symbol, this.text, this.title, this.badge = false});

  /// The app's back button: Apple's chevron.
  factory HeaderButton.back(VoidCallback onTap) => HeaderButton(id: 'back', label: tr('Back'), symbol: 'chevron.backward', onTap: onTap);

  final String id;
  final String label;
  final VoidCallback onTap;

  /// One of the app's icons (`Sv` ids), an SF Symbol, or a few letters.
  final String? icon;
  final String? symbol;
  final String? text;

  /// A word beside the icon ("Add"): the button becomes a glass pill.
  final String? title;
  final bool badge;
}

/// Puts a page's buttons into the glass bar while that page is the one on
/// screen. Draws nothing itself.
class GlassHeaderItems extends StatefulWidget {
  const GlassHeaderItems({super.key, this.leading = const [], this.trailing = const [], this.centerY = 30, this.dark = false, this.scrolls = false})
      : button = null,
        width = 0;

  /// The space [GlassHeaderItems.at] keeps for its button.
  final double width;

  /// One button that stands where the page put it (a back button in a
  /// custom header): it leaves a 44 pt space, and the bar places the native
  /// button at that height, on the side of the screen it sits on.
  const GlassHeaderItems.at(HeaderButton this.button, {super.key, this.dark = false, this.width = 44})
      : leading = const [],
        trailing = const [],
        scrolls = true,
        centerY = 30;

  final HeaderButton? button;

  final List<HeaderButton> leading;
  final List<HeaderButton> trailing;

  /// Where the buttons' centres sit, below the status bar.
  final double centerY;

  /// The page's header is dark: white glyphs.
  final bool dark;

  /// The buttons sit in the page's scrolling content: they move up with it.
  final bool scrolls;

  @override
  State<GlassHeaderItems> createState() => _GlassHeaderItemsState();
}

class _GlassHeaderItemsState extends State<GlassHeaderItems> {
  int order = 0;

  // for [GlassHeaderItems.at]: where the space is on its page
  double? _y;
  double _x = 0;
  bool _left = true;
  double _top = 0;

  bool get measured => widget.button != null;

  List<HeaderButton> get leading => measured ? (_left ? [widget.button!] : const []) : widget.leading;
  List<HeaderButton> get trailing => measured ? (_left ? const [] : [widget.button!]) : widget.trailing;
  double get centerY => measured ? (_y ?? 30) : widget.centerY;
  bool get scrolls => measured || widget.scrolls;

  /// Where the space sits on the page (measured against the page itself, so
  /// a page still sliding in measures as if it had arrived).
  void _measure() {
    if (!mounted || !measured) return;
    final box = context.findRenderObject();
    final page = _own?.subtreeContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || page is! RenderBox) return;
    final c = box.localToGlobal(box.size.center(Offset.zero), ancestor: page);
    // measured at scroll 0, so the bar can follow the page's scrolling
    final y = c.dy - _top + GlassHeader.instance.pxFor(_own), left = c.dx < page.size.width / 2;
    if (_y != null && (y - _y!).abs() < 0.5 && left == _left) return;
    _y = y;
    _x = c.dx;
    _left = left;
    GlassHeader.instance._touch(this);
  }

  bool _ticker = true;
  ModalRoute<dynamic>? _own;
  bool _inRoot = true;

  /// On screen: its tab is the open one and its page is the top page of the
  /// app (a sheet or dialog over it covers the bar instead).
  bool get live {
    final own = _own;
    if (!mounted || !_ticker || own == null || !own.isActive || !own.isCurrent) return false;
    final top = glassHeaderObserver.topPage;
    if (top == null) return false;
    // a page of its own on the app's navigator, or inside a tab (under the
    // tab shell, which is then the app's first and top page)
    return _inRoot ? identical(top, own) : top.isFirst;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ticker = TickerMode.of(context);
    _top = MediaQuery.paddingOf(context).top;
    _own = ModalRoute.of(context);
    _inRoot = identical(_own?.navigator, Navigator.maybeOf(context, rootNavigator: true));
    GlassHeader.instance._touch(this);
    if (measured) WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(GlassHeaderItems old) {
    super.didUpdateWidget(old);
    GlassHeader.instance._touch(this);
    if (measured) WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void dispose() {
    GlassHeader.instance._drop(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => measured ? SizedBox(width: widget.width, height: 44) : const SizedBox.shrink();
}

/// What the bar shows for the page on screen: every button its parts put
/// there, in the order they sit across the page.
class _Shown {
  _Shown(this.key, this.leading, this.trailing, this.centerY, this.dark, this.scrolls, this.pxKey);
  final Object key;
  final List<HeaderButton> leading;
  final List<HeaderButton> trailing;
  final double centerY;
  final bool dark;
  final bool scrolls;

  /// Which page of a tab shell this is (tabs share one route).
  final Object pxKey;
}

/// Which page's buttons the bar shows.
class GlassHeader extends ChangeNotifier {
  GlassHeader._() {
    // search opens over the tab: the tab's buttons step aside
    FooterSearch.instance.addListener(_schedule);
  }
  static final instance = GlassHeader._();

  final _pages = <_GlassHeaderItemsState>{};
  int _order = 0;
  final _wasLive = <_GlassHeaderItemsState, bool>{};

  /// A sheet or dialog is open over the page: the bar steps aside.
  bool covered = false;

  /// The buttons showing, if any.
  _Shown? active;

  /// How far each page's own scroll has gone; buttons in scrolling content
  /// follow it.
  final _px = <Object, double>{};
  double get px => active == null ? 0 : (_px[active!.pxKey] ?? 0);

  /// For a button measured now: the scroll its page is at, if it is the page on screen.
  double pxFor(Object? route) => active != null && identical(active!.key, route) ? px : 0;

  /// Host hook: move the buttons now (no animation).
  void Function()? onMove;

  /// Host hook: fade the buttons (no animation).
  void Function(double v)? onVeil;
  double _veil = 1;

  /// The page is veiled while the footer's pill is dragged: its buttons fade
  /// with it (1: shown, 0: gone).
  void veil(double v) {
    final x = v.clamp(0.0, 1.0);
    if ((x - _veil).abs() < 0.01 && x != 0 && x != 1) return;
    if (x == _veil) return;
    _veil = x;
    onVeil?.call(x);
  }

  /// Fed by the app's scroll notifications (top-level vertical scrolls).
  void onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || n is! ScrollUpdateNotification) return;
    final a = active;
    if (a == null) return;
    _px[a.pxKey] = n.metrics.pixels;
    if (a.scrolls) onMove?.call();
  }

  void _touch(_GlassHeaderItemsState p) {
    _pages.add(p);
    _schedule();
  }

  void _drop(_GlassHeaderItemsState p) {
    _pages.remove(p);
    _wasLive.remove(p);
    _schedule();
  }

  // After the frame: a page pushed or popped and the page under it have
  // both settled, so the bar goes straight from one set of buttons to the
  // next (a morph) instead of passing through empty.
  bool _queued = false;
  void _schedule() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      _recompute();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _recompute() {
    _GlassHeaderItemsState? best;
    for (final p in _pages) {
      final live = p.live;
      // the page that most recently came on screen wins
      if (live && _wasLive[p] != true) p.order = ++_order;
      _wasLive[p] = live;
      if (live && (best == null || p.order > best.order)) best = p;
    }
    if (best == null) {
      active = null;
    } else {
      // everything the same page put in the bar, measured buttons too
      final route = best._own;
      final parts = [
        for (final p in _pages)
          if (identical(p._own, route) && _wasLive[p] == true && (!p.measured || p._y != null)) p
      ];
      parts.sort((a, b) => a._x.compareTo(b._x));
      final fixed = parts.where((p) => !p.measured).toList();
      final measuredYs = [for (final p in parts) if (p.measured) p.centerY];
      active = _Shown(
        route ?? best,
        [for (final p in parts) ...p.leading],
        [for (final p in parts) ...p.trailing],
        fixed.isNotEmpty ? fixed.first.centerY : (measuredYs.isEmpty ? 30 : measuredYs.reduce((a, b) => a < b ? a : b)),
        parts.any((p) => p.widget.dark),
        parts.any((p) => p.scrolls),
        best,
      );
    }
    notifyListeners();
  }

  void tap(String id) {
    final a = active;
    if (a == null || covered) return;
    for (final b in [...a.leading, ...a.trailing]) {
      if (b.id == id) return b.onTap();
    }
  }
}

/// Watches the app's own navigator: any page pushed or popped can change
/// which page is on screen; a sheet or dialog on top covers the bar.
class GlassHeaderObserver extends NavigatorObserver {
  final _stack = <Route<dynamic>>[];

  static bool _overlay(Route<dynamic> r) => r is PopupRoute || r is CupertinoSheetRoute;

  /// The top page of the app, under any sheets and dialogs.
  Route<dynamic>? get topPage {
    for (final r in _stack.reversed) {
      if (!_overlay(r) && r.isActive) return r;
    }
    return null;
  }

  void _changed() {
    final h = GlassHeader.instance;
    h.covered = _stack.isNotEmpty && _overlay(_stack.last);
    h._schedule();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _changed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _changed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _stack.indexOf(oldRoute);
    if (i >= 0 && newRoute != null) {
      _stack[i] = newRoute;
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _changed();
  }
}

final glassHeaderObserver = GlassHeaderObserver();

/// The native strip itself, laid over the whole app (above the navigator).
class GlassHeaderHost extends StatefulWidget {
  const GlassHeaderHost({super.key});

  @override
  State<GlassHeaderHost> createState() => _GlassHeaderHostState();
}

class _GlassHeaderHostState extends State<GlassHeaderHost> {
  MethodChannel? _channel;
  List<Rect> _holes = const [];
  final _icons = <String, Uint8List>{};
  String _sent = '';
  double _top = 0;

  @override
  void initState() {
    super.initState();
    GlassHeader.instance.addListener(_send);
    GlassHeader.instance.onMove = _move;
    GlassHeader.instance.onVeil = (v) => _channel?.invokeMethod('move', {'veil': v});
  }

  @override
  void dispose() {
    GlassHeader.instance.removeListener(_send);
    GlassHeader.instance.onMove = null;
    GlassHeader.instance.onVeil = null;
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  Future<Object?> _item(HeaderButton b) async {
    Uint8List? png;
    final icon = b.icon;
    if (icon != null) {
      png = _icons[icon] ??= (await svgPng(kSvgs[icon] ?? '<svg viewBox="0 0 24 24"></svg>', Colors.black, 22))!;
    }
    return {
      'id': b.id,
      'label': b.label,
      'badge': b.badge,
      if (png != null) 'icon': png,
      if (b.symbol != null) 'symbol': b.symbol,
      if (b.text != null) 'text': b.text,
      if (b.title != null) 'title': b.title,
    };
  }

  double _fade(double y) => ((y - 14) / 36).clamp(0.0, 1.0);

  /// While the page scrolls: the buttons follow it, frame by frame.
  void _move() {
    final h = GlassHeader.instance;
    final a = h.active;
    if (a == null || !a.scrolls || h.covered || FooterSearch.instance.isOpen) return;
    final y = _top + a.centerY - h.px;
    _channel?.invokeMethod('move', {'centerY': y, 'opacity': _fade(y)});
  }

  Future<void> _send() async {
    final h = GlassHeader.instance;
    final a = h.active;
    final top = _top;
    final visible = a != null && !h.covered && !FooterSearch.instance.isOpen;
    // skip repeats (a rebuild of the same page with the same buttons)
    final key = visible
        ? '${identityHashCode(a.key)}|${a.centerY}|${a.dark}|${a.scrolls}|'
            '${a.leading.map((b) => '${b.id}${b.badge}${b.text}${b.title}').join(',')}/${a.trailing.map((b) => '${b.id}${b.badge}${b.text}${b.title}').join(',')}'
        : 'hidden';
    if (key == _sent) return;
    _sent = key;
    final update = <String, Object?>{'visible': visible};
    if (visible) {
      final y = top + a.centerY - (a.scrolls ? h.px : 0);
      update['centerY'] = y;
      update['opacity'] = _fade(y);
      update['dark'] = a.dark;
      update['leading'] = [for (final b in a.leading) await _item(b)];
      update['trailing'] = [for (final b in a.trailing) await _item(b)];
    }
    if (!visible && mounted) setState(() => _holes = const []);
    await _channel?.invokeMethod('update', update);
  }

  void _created(int id) {
    final c = MethodChannel('uikit_tab_bar/glass_header_$id');
    _channel = c;
    c.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'tap':
          HapticFeedback.selectionClick();
          GlassHeader.instance.tap(call.arguments as String);
        case 'frames':
          final m = Map<String, Object?>.from(call.arguments as Map);
          final holes = [
            for (final v in m.values)
              if (v is List && v.length == 4)
                Rect.fromLTWH((v[0] as num).toDouble(), (v[1] as num).toDouble(), (v[2] as num).toDouble(), (v[3] as num).toDouble()),
          ];
          if (mounted) setState(() => _holes = GlassHeader.instance.active == null || GlassHeader.instance.covered ? const [] : holes);
      }
      return null;
    });
    _sent = '';
    _send();
  }

  @override
  Widget build(BuildContext context) {
    final top = _top = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: top + 96,
      // Only the buttons take touches; everywhere else the page below gets them.
      child: _OnlyIn(
        rects: _holes,
        child: UiKitView(
          viewType: 'uikit_tab_bar/glass_header',
          creationParams: const <String, Object?>{'visible': false},
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _created,
        ),
      ),
    );
  }
}

/// Hit-tests its child only inside [rects].
class _OnlyIn extends SingleChildRenderObjectWidget {
  const _OnlyIn({required this.rects, required super.child});
  final List<Rect> rects;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOnlyIn(rects);

  @override
  void updateRenderObject(BuildContext context, _RenderOnlyIn r) => r.rects = rects;
}

class _RenderOnlyIn extends RenderProxyBox {
  _RenderOnlyIn(this.rects);
  List<Rect> rects;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!rects.any((r) => r.inflate(4).contains(position))) return false;
    return super.hitTest(result, position: position);
  }
}
