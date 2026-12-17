import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'kit.dart' show motionOff;

/// How the page changes when the open tab changes.
enum TabMotion {
  /// A plain crossfade.
  fade('Fade'), // i18n: keep

  /// The new page drifts a little in from the side you're heading to, and fades in.
  shift('Shift + fade'), // i18n: keep

  /// The pages push each other across the screen.
  slide('Full slide'), // i18n: keep

  /// The new page grows from just under full size, and fades in.
  zoom('Zoom + fade'); // i18n: keep

  const TabMotion(this.label);
  final String label;

  /// The style in use. TEMPORARY: picked from Account while we compare them.
  static final current = ValueNotifier<TabMotion>(TabMotion.shift);
  static const _key = 'tab_motion';

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final name = p.getString(_key);
    current.value = TabMotion.values.firstWhere((m) => m.name == name, orElse: () => TabMotion.shift);
  }

  static Future<void> next() async {
    current.value = TabMotion.values[(current.value.index + 1) % TabMotion.values.length];
    (await SharedPreferences.getInstance()).setString(_key, current.value.name);
  }
}

/// The tab pages, kept alive like an [IndexedStack], animated when the open
/// tab changes (see [TabMotion]). The page left behind stays underneath, so
/// nothing flashes through.
class FadingTabs extends StatefulWidget {
  const FadingTabs({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadingTabs> createState() => _FadingTabsState();
}

class _FadingTabsState extends State<FadingTabs> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, value: 1)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _previous = null);
    });

  /// The page being left, while the change runs.
  int? _previous;

  /// 1 when the new tab is to the right of the old one, -1 to the left.
  double _dir = 1;

  TabMotion get _motion => TabMotion.current.value;

  @override
  void initState() {
    super.initState();
    if (!motionOff) TabMotion.load();
  }

  @override
  void didUpdateWidget(FadingTabs old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (motionOff) {
      _previous = null;
      _t.value = 1;
      return;
    }
    _previous = old.index;
    _dir = widget.index > old.index ? 1 : -1;
    _t.duration = Duration(milliseconds: switch (_motion) { TabMotion.slide => 340, TabMotion.fade => 200, _ => 260 });
    _t.forward(from: 0);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  /// Opacity, sideways offset and scale for page [i] right now.
  (double, double, double) _look(int i, double width) {
    final running = _previous != null;
    final incoming = running && i == widget.index;
    final outgoing = running && i == _previous;
    if (!incoming && !outgoing) return (1, 0, 1);
    final raw = _t.value;
    final fadeIn = Curves.easeOut.transform(raw);
    final t = Curves.easeOutCubic.transform(raw);
    return switch (_motion) {
      TabMotion.fade => incoming ? (fadeIn, 0, 1) : (1, 0, 1),
      TabMotion.shift => incoming ? (fadeIn, _dir * 24 * (1 - t), 1) : (1, 0, 1),
      TabMotion.slide => incoming ? (1, _dir * width * (1 - t), 1) : (1, -_dir * width * t, 1),
      TabMotion.zoom => incoming ? (fadeIn, 0, 0.96 + 0.04 * t) : (1, 0, 1),
    };
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      Widget page(int i) {
        final current = i == widget.index;
        final visible = current || i == _previous;
        return Offstage(
          key: ValueKey(i),
          offstage: !visible,
          child: TickerMode(
            enabled: current,
            child: IgnorePointer(
              ignoring: !current,
              // Always the same wrappers, so a page is never re-parented.
              child: AnimatedBuilder(
                animation: _t,
                child: widget.children[i],
                builder: (_, child) {
                  final (o, dx, s) = _look(i, c.maxWidth);
                  return Opacity(
                    opacity: o.clamp(0.0, 1.0),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.translationValues(dx, 0, 0)..multiply(Matrix4.diagonal3Values(s, s, 1)),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ),
        );
      }

      // Hidden pages first, then the one being left, then the open one on top.
      final order = [
        for (var i = 0; i < widget.children.length; i++)
          if (i != widget.index && i != _previous) i,
        if (_previous != null && _previous != widget.index) _previous!,
        if (widget.index >= 0 && widget.index < widget.children.length) widget.index,
      ];
      return Stack(fit: StackFit.expand, children: [for (final i in order) page(i)]);
    });
  }
}
