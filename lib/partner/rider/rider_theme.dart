import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// Light, dark or as the phone is set.
enum RiderLook { auto, light, dark }

/// Where the rider's choice is kept.
const kRiderLookKey = 'rider.look';

class RiderLookNotifier extends StateNotifier<RiderLook> {
  RiderLookNotifier(this._ref) : super(_read(_ref));
  final Ref _ref;

  static RiderLook _read(Ref ref) {
    final v = ref.read(keyValueStoreProvider).getString(kRiderLookKey);
    return RiderLook.values.firstWhere((l) => l.name == v, orElse: () => RiderLook.auto);
  }

  Future<void> set(RiderLook look) async {
    state = look;
    await _ref.read(keyValueStoreProvider).setString(kRiderLookKey, look.name);
  }
}

/// The rider's Light / Dark / Auto choice (Auto follows the phone).
final riderLookProvider = StateNotifierProvider<RiderLookNotifier, RiderLook>((ref) => RiderLookNotifier(ref));

/// Whether rider screens are dark now.
bool riderIsDark(BuildContext context, RiderLook look) => switch (look) {
      RiderLook.dark => true,
      RiderLook.light => false,
      RiderLook.auto => MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark,
    };

// The customer kit has light colours only (const tokens, drawn straight by
// its widgets), so the rider's dark look is one colour transform over the
// rider's screens and sheets: lightness flips, hues stay (blue stays blue,
// green stays green, amber stays amber), and the ends are softened so white
// cards become a deep blue-grey and navy text an off-white. Contrast between
// any two colours is kept, since the flip keeps their distance in lightness.
const _soft = 0.9;
const _lift = [14.0, 17.0, 24.0];
const _m = [
  [0.574, -1.430, -0.144],
  [-0.426, -0.430, -0.144],
  [-0.426, -1.430, 0.856],
];

/// The 5x4 matrix of the dark look (for [ColorFilter.matrix]).
final List<double> kRiderDarkMatrix = [
  for (var r = 0; r < 3; r++) ...<double>[for (final c in _m[r]) c * _soft, 0.0, 255 * _soft + _lift[r]],
  0.0, 0.0, 0.0, 1.0, 0.0,
];

/// [c] as the dark look draws it.
Color riderDarkColor(Color c) {
  final x = [c.r * 255, c.g * 255, c.b * 255];
  int ch(int r) => (x[0] * _m[r][0] * _soft + x[1] * _m[r][1] * _soft + x[2] * _m[r][2] * _soft + 255 * _soft + _lift[r]).round().clamp(0, 255);
  return Color.fromARGB((c.a * 255).round(), ch(0), ch(1), ch(2));
}

/// Draws [child] in the dark look when the rider's choice (or the phone)
/// says so. Only once: inside another RiderAppearance it changes nothing,
/// so the shell may wrap the whole rider app and the screens their own pages.
class RiderAppearance extends ConsumerStatefulWidget {
  const RiderAppearance({super.key, required this.child});
  final Widget child;

  /// True below a RiderAppearance that is drawing dark.
  static bool isDark(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_RiderDark>()?.dark ?? false;

  @override
  ConsumerState<RiderAppearance> createState() => _RiderAppearanceState();
}

class _RiderAppearanceState extends ConsumerState<RiderAppearance> {
  // Keeps the page's state when the look changes (the child moves in or
  // out of the filter).
  final _keep = GlobalKey();

  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<_RiderDark>() != null) return widget.child;
    final dark = riderIsDark(context, ref.watch(riderLookProvider));
    final child = KeyedSubtree(key: _keep, child: widget.child);
    if (!dark) return _RiderDark(dark: false, child: child);
    final top = MediaQuery.paddingOf(context).top;
    return _RiderDark(
      dark: true,
      child: Stack(fit: StackFit.passthrough, children: [
        ColorFiltered(key: const ValueKey('rider-dark'), colorFilter: ColorFilter.matrix(kRiderDarkMatrix), child: child),
        // Light status bar icons over the dark page (drawn last, so it wins).
        if (top > 0)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top,
            child: const IgnorePointer(
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
                child: SizedBox.expand(),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Keeps a photo in its true colours inside the dark look (the flip,
/// applied twice, gives the colours back near enough).
class RiderTrueColours extends StatelessWidget {
  const RiderTrueColours({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      RiderAppearance.isDark(context) ? ColorFiltered(colorFilter: ColorFilter.matrix(kRiderDarkMatrix), child: child) : child;
}

class _RiderDark extends InheritedWidget {
  const _RiderDark({required this.dark, required super.child});
  final bool dark;

  @override
  bool updateShouldNotify(_RiderDark old) => old.dark != dark;
}
