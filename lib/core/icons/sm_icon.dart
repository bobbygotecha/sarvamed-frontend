import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sm_icon_data.dart';

/// Names for the icons in `sm_icon_data.dart` (copied from the design canvas).
abstract final class SmIcons {
  static const homeFilled = 'ia4b00c';
  static const homeTitle = 'i27c9c7';
  static const orders = 'i4d7b0e';
  static const homeSelected = 'ia4b00d';
  static const ordersFilled = 'i4d7b0f';
  static const familyFilled = 'i30df1e';
  static const recordsFilled = 'id52dd4';
  static const accountFilled = 'i49f3a0';
  static const family = 'i30df1d';
  static const records = 'id52dd3';
  static const account = 'i49f39f';
  static const chevronDown = 'ib032d9';
  static const chevronRightGrey = 'i7d348b';
  static const chevronRight16 = 'i039a88';
  static const bell = 'iaac9a5';
  static const search = 'i0f84d0';
  static const camera = 'ide6a1d';
  static const arrowSmall = 'ia012b3';
  static const medicine = 'i24a4fc';
  static const doctor = 'i7f8ecb';
  static const lab = 'i7976be';
  static const more = 'i64e4ba';
  static const sparkle = 'i57ca2c';
  static const arrowRight = 'iedc8f5';
  static const insightsArt = 'ib1dffc';
  static const plus = 'ib52136';
  static const close = 'ic3f3a8';
  static const sheetArrow = 'ifc1425';
  static const chipClock = 'i81251a';
  static const send = 'ib36167';
}

/// One of the design's SVG icons. Uses `currentColor`, so [color] tints it.
class SmIcon extends StatelessWidget {
  const SmIcon(
    this.id, {
    super.key,
    this.size = 24,
    this.width,
    this.height,
    this.color,
    this.outline = false,
  });

  final String id;
  final double size;
  final double? width;
  final double? height;
  final Color? color;

  /// Draws a normally filled icon as an outline.
  final bool outline;

  static final Map<String, String> _cache = {};

  /// Icons that another app of this project adds at start-up (the Partner
  /// app's tab icons), drawn like the design's own. Ids here never replace
  /// one of [smIconSvgs].
  static final Map<String, String> extra = {};

  /// The icon's SVG source (with `currentColor`), as drawn here.
  static String svgOf(String id, {bool outline = false}) => _svg(id, outline);

  static String _svg(String id, bool outline) {
    final key = '$id/$outline';
    return _cache.putIfAbsent(key, () {
      var svg = smIconSvgs[id] ?? extra[id] ?? '<svg viewBox="0 0 24 24"></svg>';
      svg = svg.replaceAll(RegExp(r' style="[^"]*"'), '');
      if (outline) svg = svg.replaceFirst('fill="currentColor"', 'fill="none"');
      return svg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tint = color ?? IconTheme.of(context).color ?? const Color(0xFF000000);
    return SvgPicture.string(
      _svg(id, outline),
      width: width ?? size,
      height: height ?? size,
      theme: SvgTheme(currentColor: tint),
      excludeFromSemantics: true,
    );
  }
}
