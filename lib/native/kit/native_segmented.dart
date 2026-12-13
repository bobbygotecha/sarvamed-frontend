import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass_footer.dart' show svgPng;
import 'kit.dart' show Sv;
import 'svgs_data.dart';

/// Apple's own segmented control (on Liquid Glass) for a row of choices,
/// on iOS 26 ([glassHeaderOn]); callers draw their own elsewhere.
class NativeSegmented extends StatefulWidget {
  const NativeSegmented({super.key, required this.labels, required this.index, required this.onChanged, this.height = 44});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final double height;

  @override
  State<NativeSegmented> createState() => _NativeSegmentedState();
}

class _NativeSegmentedState extends State<NativeSegmented> {
  MethodChannel? _channel;

  @override
  void didUpdateWidget(NativeSegmented old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index || old.labels.join('|') != widget.labels.join('|')) {
      _channel?.invokeMethod('update', {'labels': widget.labels, 'index': widget.index});
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.height,
        child: UiKitView(
          viewType: 'uikit_tab_bar/segmented',
          creationParams: {'labels': widget.labels, 'index': widget.index},
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: (id) {
            final c = MethodChannel('uikit_tab_bar/segmented_$id');
            _channel = c;
            c.setMethodCallHandler((call) async {
              if (call.method == 'select') {
                HapticFeedback.selectionClick();
                widget.onChanged(call.arguments as int);
              }
              return null;
            });
          },
        ),
      );
}

/// A pill in [NativeChips]: a name, with initials in a small circle.
class ChipChoice {
  const ChipChoice(this.label, {this.initials});
  final String label;
  final String? initials;
}

/// A row of choice pills on Apple's Liquid Glass (the people filter), on
/// iOS 26; callers draw their own elsewhere.
class NativeChips extends StatefulWidget {
  const NativeChips({super.key, required this.items, required this.index, required this.onChanged, this.dark = true});

  final List<ChipChoice> items;
  final int index;
  final ValueChanged<int> onChanged;
  final bool dark;

  @override
  State<NativeChips> createState() => _NativeChipsState();
}

class _NativeChipsState extends State<NativeChips> {
  MethodChannel? _channel;

  Map<String, Object?> get _params => {
        'items': [
          for (final c in widget.items) {'label': c.label, if (c.initials != null) 'initials': c.initials}
        ],
        'index': widget.index,
        'dark': widget.dark,
      };

  String _sig(NativeChips w) => '${w.index}|${w.dark}|${w.items.map((c) => '${c.label}/${c.initials}').join(',')}';

  @override
  void didUpdateWidget(NativeChips old) {
    super.didUpdateWidget(old);
    if (_sig(old) != _sig(widget)) _channel?.invokeMethod('update', _params);
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 42,
        child: UiKitView(
          viewType: 'uikit_tab_bar/chips',
          creationParams: _params,
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: (id) {
            final c = MethodChannel('uikit_tab_bar/chips_$id');
            _channel = c;
            c.setMethodCallHandler((call) async {
              if (call.method == 'select') widget.onChanged(call.arguments as int);
              return null;
            });
          },
        ),
      );
}

/// One of the app's everyday controls drawn by Apple on Liquid Glass
/// (iOS 26): `primary`, `secondary`, `chip` or `switch`. Sized by its parent.
class NativeControl extends StatefulWidget {
  const NativeControl({
    super.key,
    required this.kind,
    this.label = '',
    this.fontAsset = 'assets/fonts/PlusJakartaSans-700.ttf',
    this.size = 16,
    this.enabled = true,
    this.loading = false,
    this.selected = false,
    this.on = false,
    this.tint,
    this.fg,
    this.arrow = false,
    this.icon,
    this.radius = 0,
    this.onTap,
    this.onToggle,
  });

  final String kind;
  final String label;
  final String fontAsset;
  final double size;
  final bool enabled;
  final bool loading;
  final bool selected;
  final bool on;
  final Color? tint;
  final Color? fg;
  final bool arrow;

  /// The icon beside the label, as a PNG (see [controlIcon]).
  final Uint8List? icon;
  final double radius;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onToggle;

  @override
  State<NativeControl> createState() => _NativeControlState();
}

class _NativeControlState extends State<NativeControl> {
  MethodChannel? _channel;

  Map<String, Object?> get _params {
    final w = widget;
    return {
      'kind': w.kind,
      'label': w.label,
      'fontAsset': w.fontAsset,
      'size': w.size,
      'enabled': w.enabled,
      'loading': w.loading,
      'selected': w.selected,
      'on': w.on,
      if (w.tint != null) 'tint': w.tint!.toARGB32(),
      if (w.fg != null) 'fg': w.fg!.toARGB32(),
      'arrow': w.arrow,
      if (w.icon != null) 'icon': w.icon,
      'radius': w.radius,
    };
  }

  String _sig(NativeControl w) =>
      '${w.kind}|${w.label}|${w.size}|${w.enabled}|${w.loading}|${w.selected}|${w.on}|${w.tint}|${w.fg}|${w.arrow}|${w.icon?.length}|${w.radius}';

  @override
  void didUpdateWidget(NativeControl old) {
    super.didUpdateWidget(old);
    if (_sig(old) != _sig(widget)) _channel?.invokeMethod('update', _params);
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UiKitView(
        viewType: 'uikit_tab_bar/control',
        creationParams: _params,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: (id) {
          final c = MethodChannel('uikit_tab_bar/control_$id');
          _channel = c;
          c.setMethodCallHandler((call) async {
            switch (call.method) {
              case 'tap':
                HapticFeedback.lightImpact();
                widget.onTap?.call();
              case 'toggle':
                HapticFeedback.selectionClick();
                widget.onToggle?.call(call.arguments as bool);
            }
            return null;
          });
        },
      );
}

final _iconCache = <Object, Uint8List>{};

/// A control's icon as a PNG for the native side: one of the app's `Sv`
/// icons or a font icon (`Icon`); anything else has none. Null until drawn
/// (then [onReady] runs so the caller can rebuild).
Uint8List? controlIcon(Widget? icon, VoidCallback onReady) {
  if (icon == null) return null;
  final Object key;
  if (icon is Sv) {
    key = icon.id;
  } else if (icon is Icon && icon.icon != null) {
    key = icon.icon!;
  } else {
    return null;
  }
  final hit = _iconCache[key];
  if (hit != null) return hit;
  () async {
    Uint8List? png;
    if (icon is Sv) {
      png = await svgPng(kSvgs[icon.id] ?? '<svg viewBox="0 0 24 24"></svg>', Colors.black, 22);
    } else if (icon is Icon) {
      png = await _glyphPng(icon.icon!);
    }
    if (png != null) {
      _iconCache[key] = png;
      onReady();
    }
  }();
  return null;
}

Future<Uint8List?> _glyphPng(IconData d) async {
  const size = 22.0, scale = 3.0;
  final tp = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: String.fromCharCode(d.codePoint),
      style: TextStyle(fontFamily: d.fontFamily, package: d.fontPackage, fontSize: size * scale, color: Colors.black),
    ),
  )..layout();
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  tp.paint(canvas, Offset((size * scale - tp.width) / 2, (size * scale - tp.height) / 2));
  final img = await rec.endRecording().toImage((size * scale).round(), (size * scale).round());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  return bytes?.buffer.asUint8List();
}

/// Shows [native] (Apple's control) while its page stands still, and
/// [fallback] (the app's own drawing of it) while the page is moving: being
/// pushed, popped, swiped back or shrunk behind a sheet. Native views can't
/// slide in step with the page and flash over the next one, so the app's
/// version stands in for those moments.
class SettledNative extends StatefulWidget {
  const SettledNative({super.key, required this.native, required this.fallback});
  final WidgetBuilder native;
  final WidgetBuilder fallback;

  @override
  State<SettledNative> createState() => _SettledNativeState();
}

class _SettledNativeState extends State<SettledNative> {
  Animation<double>? _a, _b;
  bool _settled = true;

  bool _still(Animation<double>? a) =>
      a == null || a.status == AnimationStatus.completed || a.status == AnimationStatus.dismissed;

  void _check() {
    final s = _still(_a) && _still(_b);
    if (s != _settled && mounted) setState(() => _settled = s);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final r = ModalRoute.of(context);
    if (!identical(r?.animation, _a) || !identical(r?.secondaryAnimation, _b)) {
      _a?.removeStatusListener(_status);
      _b?.removeStatusListener(_status);
      _a = r?.animation;
      _b = r?.secondaryAnimation;
      _a?.addStatusListener(_status);
      _b?.addStatusListener(_status);
    }
    _settled = _still(_a) && _still(_b);
  }

  void _status(AnimationStatus _) => _check();

  @override
  void dispose() {
    _a?.removeStatusListener(_status);
    _b?.removeStatusListener(_status);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _settled ? widget.native(context) : widget.fallback(context);
}
