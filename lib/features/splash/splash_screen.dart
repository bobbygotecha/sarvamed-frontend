import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/sm_logo.dart';
import '../../core/widgets/swara.dart';
import '../auth/auth_controller.dart';

/// Brand moment, then on to the right place: home when signed in, sign-in
/// when the walkthrough was seen, otherwise the walkthrough.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduced = SmMotion.reduced(context);
    _c.duration = reduced
        ? const Duration(milliseconds: 600)
        : const Duration(milliseconds: 3800);
    _c.forward().whenComplete(_leave);
  }

  void _leave() {
    if (!mounted) return;
    final auth = ref.read(authStateProvider);
    final to = auth.signedIn ? '/home' : (auth.onboarded ? '/login' : '/welcome');
    context.go(to);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _in(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _c, curve: Interval(a, b, curve: curve));

  @override
  Widget build(BuildContext context) {
    final swara = _in(0.0, 0.3, Curves.easeOutBack);
    final logo = _in(0.25, 0.55);
    final tag = _in(0.55, 0.8);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: SmColors.heroBand),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              return Column(
                children: [
                  const Spacer(flex: 3),
                  Opacity(
                    opacity: swara.value.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.6 + 0.4 * swara.value,
                      child: const Swara(size: 150),
                    ),
                  ),
                  const SizedBox(height: SmSpace.s24),
                  Opacity(
                    opacity: logo.value,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - logo.value)),
                      child: const SmLogo(height: 48),
                    ),
                  ),
                  const SizedBox(height: SmSpace.s12),
                  Opacity(
                    opacity: tag.value,
                    child: Text(
                      'Care for everyone you love',
                      style: SmText.body.copyWith(color: SmColors.textOnDark),
                    ),
                  ),
                  const Spacer(flex: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: SmSpace.s32),
                    child: SizedBox(
                      width: 96,
                      height: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(SmRadius.pill),
                        child: LinearProgressIndicator(
                          value: _c.value,
                          backgroundColor: const Color(0x33FFFFFF),
                          valueColor: const AlwaysStoppedAnimation(SmColors.careTeal),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
