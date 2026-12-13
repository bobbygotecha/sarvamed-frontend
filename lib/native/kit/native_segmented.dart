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
