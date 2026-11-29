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

/// Swara's round avatar (used by the chat button and the chat sheet). When
/// [online] is set it shows the pulsing ring and the green dot.
class SwaraAvatar extends StatefulWidget {
  const SwaraAvatar({super.key, this.size = 40, this.online = false});

  final double size;
  final bool online;

  @override
  State<SwaraAvatar> createState() => _SwaraAvatarState();
}

class _SwaraAvatarState extends State<SwaraAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _ring =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.online && !_started && !SmMotion.reduced(context)) {
      _started = true;
      _ring.repeat();
    }
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final img = s * 1.6;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (widget.online && _started)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _ring,
                builder: (context, _) {
                  final t = Curves.easeOut.transform(_ring.value);
                  return Opacity(
                    opacity: 0.55 * (1 - t),
                    child: Transform.scale(
                      scale: 1 + 0.55 * t,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: SmColors.platinum, width: 2),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: Alignment(0, -0.4),
                  radius: 0.8,
                  colors: [Color(0xFFFFFFFF), Color(0xFFDCE8F8)],
                ),
                boxShadow: [BoxShadow(color: Color(0xE6FFFFFF), spreadRadius: 2)],
              ),
              child: ClipOval(
                child: Stack(
                  children: [
                    Positioned(
                      left: s / 2 - img / 2,
                      top: -2,
                      width: img,
                      height: img,
                      child: Image.asset(SwaraMood.hello.asset, fit: BoxFit.contain, excludeFromSemantics: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.online)
            Positioned(
              right: -1,
              bottom: 1,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF3FBF7F),
                  border: Border.all(color: SmColors.sapphire, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
