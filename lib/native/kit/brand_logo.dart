import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The SarvaMed wordmark (सर्व, the pill, Med), for places that name the
/// app rather than writing it out.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 28});
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'SarvaMed',
        image: true,
        child: SvgPicture.asset('assets/brand/sarvamed-logo.svg', height: height, excludeFromSemantics: true),
      );
}
