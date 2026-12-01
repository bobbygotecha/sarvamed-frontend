import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../dc/dc_bindings.dart' show dcLastOrderId, dcUseWallet;
import '../data/session.dart';
import '../kit/kit.dart';
import '../nav.dart';

/// Waiting for the UPI app. The request is approved after a few seconds
/// (a mock of the UPI callback) and the order is placed for real.
class RxPayingScreen extends ConsumerStatefulWidget {
  const RxPayingScreen({super.key});

  @override
  ConsumerState<RxPayingScreen> createState() => _RxPayingScreenState();
}

class _RxPayingScreenState extends ConsumerState<RxPayingScreen> with TickerProviderStateMixin {
  int _step = 1;
  int _secs = 299;
  Timer? _clock;
  late final AnimationController _rip = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  String get _app => switch (nPayMethod) {
        'PhonePe' => 'PhonePe',
        'HDFC Bank card' => 'your bank app',
        'Cash on delivery' => 'Google Pay',
        _ => 'Google Pay'
      };
  String get _mark => switch (nPayMethod) { 'PhonePe' => 'Pe', 'HDFC Bank card' => 'HDFC', _ => 'GPay' };

  @override
  void initState() {
    super.initState();
    if (motionOff) return;
    _rip.repeat();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _secs > 0) setState(() => _secs--);
    });
    Future<void>.delayed(const Duration(milliseconds: 3800), _approve);
  }

  Future<void> _approve() async {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _step = 2);
    try {
      final o = await ref
          .read(apiClientProvider)
          .send('POST', '/orders/from-cart', body: {'paymentMethod': 'upi', 'useWallet': dcUseWallet}) as Map;
      dcLastOrderId = '${o['publicId']}';
    } catch (_) {
      // the design has no error state for this step
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    replace(context, 'RxPlaced');
  }

  @override
  void dispose() {
    _clock?.cancel();
    _rip.dispose();
    super.dispose();
  }

  Widget _glass({required Widget child, EdgeInsets padding = EdgeInsets.zero, double radius = 24}) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient:
                  const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [Color(0x29FFFFFF), Color(0x0DFFFFFF)]),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: child,
          ),
        ),
      );

  Widget _chip(String icon, String text) => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0x1AFFFFFF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x38FFFFFF)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Sv(icon, size: 14, color: Colors.white),
              const SizedBox(width: 6),
              T(text, size: 13, w: 800, color: Colors.white),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final mm = '${_secs ~/ 60}:${(_secs % 60).toString().padLeft(2, '0')}';
    Widget step(int i, String text) {
      final done = i < _step;
      final active = i == _step;
      return Row(children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? Colors.white : null,
            border: done ? null : Border.all(color: active ? Colors.white : const Color(0x4DFFFFFF), width: active ? 2 : 1.5),
            boxShadow: active ? [sh(0, 0, 0, const Color(0x1FFFFFFF), spread: 5)] : const [],
          ),
          child: Center(
              child: T(done ? '✓' : '${i + 1}',
                  size: 13, w: 800, color: done ? kSapphire : (active ? Colors.white : const Color(0xFF9FB0C8)))),
        ),
        const SizedBox(width: 12),
        Expanded(child: T(text, size: 14, w: 700, color: done || active ? Colors.white : const Color(0xFF9FB0C8))),
      ]);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: const Color(0xFF0D1E36),
          body: Stack(children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.4, -0.8),
                    radius: 1.2,
                    colors: [kAzure, kSapphire, Color(0xFF0D1E36)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
            ),
            _blob(top + 420, -130, null, 360, const Color(0x8C4678C8)),
            _blob(top + 560, null, -140, 380, const Color(0x59B4CCCB)),
            Positioned(
              top: top + 110,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 380,
                  height: 360,
                  decoration:
                      const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0x5296B9F0), Color(0x0096B9F0)])),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 22, 20, bottom > 0 ? bottom : 26),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _chip('k6f360d', 'Secured by UPI'),
                  _chip('k0f2d21', mm),
                ]),
                const SizedBox(height: 40),
                Bob(
                  dy: 8,
                  rotate: 0,
                  child: SizedBox(
                    width: 180,
                    height: 180,
                    child: Stack(children: [
                      for (final d in const [0.0, 0.5])
                        AnimatedBuilder(
                          animation: _rip,
                          builder: (_, __) {
                            final v = motionOff ? 0.0 : (_rip.value + d) % 1;
                            return Positioned.fill(
                              child: Transform.scale(
                                scale: 0.75 + 0.45 * v,
                                child: Opacity(
                                  opacity: motionOff ? 1 : (1 - v),
                                  child: Container(
                                      decoration: BoxDecoration(
                                          shape: BoxShape.circle, border: Border.all(color: const Color(0x59FFFFFF), width: 1.5))),
                                ),
                              ),
                            );
                          },
                        ),
                      Positioned.fill(
                        left: 30,
                        top: 30,
                        right: 30,
                        bottom: 30,
                        child: Container(
                          decoration:
                              BoxDecoration(borderRadius: BorderRadius.circular(40), boxShadow: [sh(0, 16, 40, const Color(0x4D040C18))]),
                          child: _glass(
                            radius: 40,
                            child: Center(
                              child: Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: [sh(0, 10, 24, const Color(0x4D040C18))]),
                                child: Center(child: T(_mark, size: _mark.length > 3 ? 17 : 21, w: 800, color: const Color(0xFF1A56C4))),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0x24B4CCCB),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0x59B4CCCB)),
                  ),
                  child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [T('PAYING SARVAMED', size: 12, w: 800, ls: 0.08, color: Color(0xFFD2E3E2))]),
                ),
                const SizedBox(height: 12),
                const T('₹590', size: 48, w: 800, lh: 1, ls: -0.04, color: Colors.white),
                const SizedBox(height: 10),
                SizedBox(
                  width: 300,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: T(
                      _step >= 2 ? 'Payment approved. Placing your order…' : 'Open $_app and approve the request.',
                      key: ValueKey(_step),
                      size: 15,
                      lh: 1.5,
                      color: const Color(0xFFD6E0EE),
                      align: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: [sh(0, 16, 40, const Color(0x4D040C18))]),
                  child: _glass(
                    padding: const EdgeInsets.all(18),
                    child: VStack(gap: 14, [
                      step(0, 'Request sent to ananya@okhdfc'),
                      step(1, 'Approve in $_app'),
                      step(2, 'Confirming your order'),
                    ]),
                  ),
                ),
                const Spacer(),
                const T('Please don’t close the app', size: 13, color: Color(0xFFC4D0E0)),
                const SizedBox(height: 2),
                Tap(
                  onTap: () async {
                    final ok =
                        await confirm(context, 'Cancel payment?', 'Your cart stays as it is.', ok: 'Cancel payment', destructive: true);
                    if (ok && context.mounted) replace(context, 'PaymentFailed');
                  },
                  child: const SizedBox(height: 44, child: Center(child: T('Cancel payment', size: 14, w: 700, color: Colors.white))),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _blob(double top, double? left, double? right, double size, Color c) => Positioned(
        top: top,
        left: left,
        right: right,
        child: Container(
          width: size,
          height: size,
          decoration:
              BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)], stops: const [0, 0.68])),
        ),
      );
}
