import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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
