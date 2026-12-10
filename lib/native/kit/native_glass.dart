import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n.dart';
import 'glass_footer.dart' show svgPng;
import 'svgs_data.dart';
import 'tokens.dart';

/// iOS 26 and later draw some controls with Apple's own Liquid Glass
/// (`GlassControls.swift` in the uikit_tab_bar package): the round back
/// button, glass buttons, the segmented control and glass chips. Everything
/// else, and tests, draw the app's own version (the `fallback`), which also
/// sets the native control's size.
final bool nativeControls = () {
  if (kIsWeb || !Platform.isIOS || Platform.environment.containsKey('FLUTTER_TEST')) return false;
  if (const bool.fromEnvironment('SARVAMED_NO_GLASS')) return false;
  final m = RegExp(r'(\d+)\.\d+').firstMatch(Platform.operatingSystemVersion);
  return (int.tryParse(m?.group(1) ?? '') ?? 0) >= 26;
}();

const _font = 'assets/fonts/PlusJakartaSans-700.ttf';
const _chevron =
    '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg>';
final _pngs = <String, Uint8List?>{};

Future<Uint8List?> _icon(String svg, Color color, double size) async {
  final key = '${svg.hashCode}:${color.toARGB32()}:$size';
  return _pngs[key] ??= await svgPng(svg, color, size);
}

/// A native control sized by its [fallback], which is drawn instead until the
/// native one is ready, and wherever native glass is not available. While
/// its page is covered (a sheet or another page over it) the drawn version
/// shows instead, so the blur and the page transitions treat it like the rest
/// of the page; the native view stays alive, hidden, for when it is back.
class _Native extends StatelessWidget {
  const _Native({super.key, required this.fallback, required this.params, required this.onCreated});
  final Widget fallback;
  final Map<String, Object?>? params;
  final ValueChanged<int> onCreated;

  @override
  Widget build(BuildContext context) {
    final p = params;
    if (p == null) return fallback;
    final covered = !(ModalRoute.of(context)?.isCurrent ?? true);
    return Stack(children: [
      if (covered) fallback else Opacity(opacity: 0, child: IgnorePointer(child: ExcludeSemantics(child: fallback))),
      Positioned.fill(
        child: Offstage(
          offstage: covered,
          child: UiKitView(
            viewType: 'uikit_tab_bar/glass_control',
            creationParams: p,
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: onCreated,
            gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
              Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
            },
          ),
        ),
      ),
    ]);
  }
}

/// A button on Apple's glass: round with an icon ([circle]), or a capsule
/// with an icon and a label. [tint] colours the glass (navy for a main
/// action, white on a dark header); [dark] is for glass on the navy headers.
class NativeGlassButton extends StatefulWidget {
  const NativeGlassButton({
    super.key,
    required this.fallback,
    required this.onTap,
    this.label = '',
    this.svg,
    this.iconKey,
    this.back = false,
    this.iconColor = kInk,
    this.iconSize = 18,
    this.ink = kInk,
    this.tint,
    this.circle = false,
    this.dark = false,
    this.fontSize = 15,
    this.arrow = false,
    this.enabled = true,
  });

  final Widget fallback;
  final VoidCallback? onTap;
  final String label;

  /// The icon: an SVG, a key of the app's icon set, or the back chevron.
  final String? svg;
  final String? iconKey;
  final bool back;
  final Color iconColor;
  final double iconSize;
  final Color ink;
  final Color? tint;
  final bool circle;
  final bool dark;
  final double fontSize;

  /// A small arrow in a circle after the label.
  final bool arrow;
  final bool enabled;

  @override
  State<NativeGlassButton> createState() => _NativeGlassButtonState();
}

class _NativeGlassButtonState extends State<NativeGlassButton> {
  Map<String, Object?>? _params;
  MethodChannel? _channel;

  @override
  void initState() {
    super.initState();
    if (nativeControls) _prepare();
  }

  Future<Map<String, Object?>> _build() async {
    final svg = widget.back ? _chevron : (widget.svg ?? (widget.iconKey == null ? null : kSvgs[widget.iconKey]));
    final image = svg == null ? null : await _icon(svg, widget.iconColor, widget.iconSize);
    return <String, Object?>{
      'kind': 'button',
      'label': widget.label.isEmpty ? '' : tr(widget.label),
      'image': image,
      'iconSize': widget.iconSize,
      'shape': widget.circle ? 'circle' : 'capsule',
      if (widget.tint != null) 'tint': widget.tint!.toARGB32(),
      'ink': widget.ink.toARGB32(),
      'dark': widget.dark,
      'fontAsset': _font,
      'fontSize': widget.fontSize,
      'arrow': widget.arrow,
      'enabled': widget.enabled,
    };
  }

  Future<void> _prepare() async {
    final params = await _build();
    if (mounted) setState(() => _params = params);
  }

  @override
  void didUpdateWidget(NativeGlassButton old) {
    super.didUpdateWidget(old);
    if (!nativeControls) return;
    // A new label, colour or state (a form becoming valid) goes to the view.
    _build().then((p) {
      if (!mounted) return;
      _params = p;
      _channel?.invokeMethod('update', p);
    });
  }

  void _created(int id) {
    _channel = MethodChannel('uikit_tab_bar/glass_control_$id')
      ..setMethodCallHandler((call) async {
        if (call.method == 'tap' && widget.enabled) {
          HapticFeedback.lightImpact();
          widget.onTap?.call();
        }
        return null;
      });
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!nativeControls) return widget.fallback;
    return Semantics(
      button: true,
      label: widget.label.isEmpty ? tr('Back') : tr(widget.label),
      child: _Native(fallback: widget.fallback, params: _params, onCreated: _created),
    );
  }
}

/// The system segmented control (iOS 26 slides a piece of glass between
/// the choices), in the app's font and colours.
class NativeSegmented extends StatefulWidget {
  const NativeSegmented({super.key, required this.labels, required this.selected, required this.onChanged, required this.fallback});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final Widget fallback;

  @override
  State<NativeSegmented> createState() => _NativeSegmentedState();
}

class _NativeSegmentedState extends State<NativeSegmented> {
  MethodChannel? _channel;

  Map<String, Object?> get _params => {
        'kind': 'segmented',
        'labels': [for (final l in widget.labels) tr(l)],
        'selected': widget.selected,
        'ink': kInk.toARGB32(),
        'muted': kSub.toARGB32(),
        'fontAsset': _font,
        'fontSize': 13.0,
      };

  void _created(int id) {
    _channel = MethodChannel('uikit_tab_bar/glass_control_$id')
      ..setMethodCallHandler((call) async {
        if (call.method == 'select') {
          HapticFeedback.selectionClick();
          widget.onChanged(call.arguments as int);
        }
        return null;
      });
  }

  @override
  void didUpdateWidget(NativeSegmented old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _channel?.invokeMethod('update', {'selected': widget.selected});
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!nativeControls) return widget.fallback;
    // New choices (a language change, Insights turned on) need a new view.
    return _Native(key: ValueKey(widget.labels.join('|')), fallback: widget.fallback, params: _params, onCreated: _created);
  }
}

/// A row of glass chips, one lit white for the current choice, with the
/// glass flowing between them as the choice moves. [initials] puts a small
/// avatar before a chip's label (empty for none).
class NativeGlassChips extends StatefulWidget {
  const NativeGlassChips({
    super.key,
    required this.labels,
    required this.initials,
    required this.selected,
    required this.onChanged,
    required this.fallback,
    this.dark = true,
  });
  final List<String> labels;
  final List<String> initials;
  final int selected;
  final ValueChanged<int> onChanged;
  final Widget fallback;
  final bool dark;

  @override
  State<NativeGlassChips> createState() => _NativeGlassChipsState();
}

class _NativeGlassChipsState extends State<NativeGlassChips> {
  MethodChannel? _channel;

  Map<String, Object?> get _params => {
        'kind': 'chips',
        'labels': [for (final l in widget.labels) tr(l)],
        'initials': widget.initials,
        'selected': widget.selected,
        'ink': kInk.toARGB32(),
        'muted': kMist.toARGB32(),
        'avatar': kSapphire.toARGB32(),
        'dark': widget.dark,
        'fontAsset': _font,
        'fontSize': 14.0,
      };

  void _created(int id) {
    _channel = MethodChannel('uikit_tab_bar/glass_control_$id')
      ..setMethodCallHandler((call) async {
        if (call.method == 'select') widget.onChanged(call.arguments as int);
        return null;
      });
  }

  @override
  void didUpdateWidget(NativeGlassChips old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _channel?.invokeMethod('update', {'selected': widget.selected});
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!nativeControls) return widget.fallback;
    return _Native(
      key: ValueKey('${widget.labels.join('|')}${widget.initials.join()}'),
      fallback: widget.fallback,
      params: _params,
      onCreated: _created,
    );
  }
}
