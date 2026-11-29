import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Swara's moods. One mood per moment, always with a soft halo.
enum SwaraMood {
  hello('assets/images/swara/swara_hello.png', 'Swara says hello'),
  happy('assets/images/swara/swara_happy.png', 'Swara is happy'),
  think('assets/images/swara/swara_think.png', 'Swara is thinking'),
  oops('assets/images/swara/swara_oops.png', 'Swara says oops'),
  sleep('assets/images/swara/swara_sleep.png', 'Swara is sleepy'),
  reading('assets/images/swara/swara_read_b.png', 'Swara is reading');

  const SwaraMood(this.asset, this.description);
  final String asset;
  final String description;
}

/// Swara, the family's little pharmacist. Bobs gently on a 3.4s loop
/// (6px travel) and never waves. Stays still when the phone asks for
/// reduced motion.
class Swara extends StatefulWidget {
  const Swara({
    super.key,
    this.mood = SwaraMood.hello,
    this.size = 160,
    this.halo = true,
    this.bob = true,
  });

  final SwaraMood mood;
  final double size;
  final bool halo;
  final bool bob;

  @override
  State<Swara> createState() => _SwaraState();
}

class _SwaraState extends State<Swara> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: SmMotion.swaraBob);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = widget.bob && !SmMotion.reduced(context);
    if (animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!animate && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      widget.mood.asset,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: widget.mood.description,
    );

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (widget.halo)
            Container(
              width: widget.size * 0.9,
              height: widget.size * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    SmColors.careTeal.withAlpha(46),
                    SmColors.careTeal.withAlpha(0),
                  ],
                ),
              ),
            ),
          AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final t = Curves.easeInOut.transform(_c.value);
              return Transform.translate(offset: Offset(0, -6 * t), child: child);
            },
            child: image,
          ),
        ],
      ),
    );
  }
}
