import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data/api_exception.dart';
import '../../core/device/checkout.dart';
import '../../core/providers.dart';
import '../../core/reporting.dart';
import '../data/format.dart';
import '../../features/auth/auth_controller.dart';
import '../data/order.dart';
import '../data/payments.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';

/// Waiting for the UPI app. Places the order, creates the payment, opens
/// the UPI app the gateway names, then checks the payment until it settles
/// (also as soon as the person comes back to the app). With sample data the
/// approval is simulated after a few seconds.
class RxPayingScreen extends ConsumerStatefulWidget {
  const RxPayingScreen({super.key});

  @override
  ConsumerState<RxPayingScreen> createState() => _RxPayingScreenState();
}

class _RxPayingScreenState extends ConsumerState<RxPayingScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  int _step = 1;
  int _secs = 299;
  Timer? _clock;
  Timer? _poll;
  String? _paymentId;
  bool _settled = false;
  bool _waiting = false;
  String _amount = '₹590';
  late final AnimationController _rip = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  String get _app => switch (payMethod) {
        'PhonePe' => 'PhonePe',
        'HDFC Bank card' => 'your bank app',
        'Cash on delivery' => 'Google Pay',
        _ => 'Google Pay'
      };
  String get _mark => switch (payMethod) { 'PhonePe' => 'Pe', 'HDFC Bank card' => 'HDFC', _ => 'GPay' };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (motionOff) return;
    _rip.repeat();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      // Live: the gateway's window keeps its own time; the clock runs only
      // while the app waits on the server.
      if (!_sample && !_waiting) return;
      if (_secs > 0) setState(() => _secs--);
      if (_secs == 0 && !_settled) _finish(false);
    });
    _start();
  }

  bool get _sample => ref.read(appConfigProvider).useSampleData;

  /// The live server's payment: Razorpay's window, the test gateway, or
  /// (older servers) a UPI app link; set once `POST /payments` answers.
  PaymentInfo? _payment;

  Future<void> _start() async {
    final api = ref.read(apiClientProvider);
    try {
      // On the live server the order already exists (placed from the cart or
      // an approved quote); with sample data the cart is placed here.
      final existing = _sample ? null : payOrderId;
      final o = existing != null
          ? Map<String, dynamic>.from(await api.getMap('/orders/$existing'))
          : Map<String, dynamic>.from(
              await api.send('POST', '/orders/from-cart', body: {'paymentMethod': 'online', 'useWallet': useWallet}) as Map);
      lastOrderId = '${o['publicId']}';
      if (o['paymentStatus'] == 'paid') return await _finish(true);
      final total = o['total'] ??
          (o['amounts'] is Map ? (o['amounts'] as Map)['total'] : null) ??
          (o['bill'] is Map ? (o['bill'] as Map)['total'] : null);
      if (total != null && mounted) setState(() => _amount = rupees(total));
      if (_sample) {
        await Future<void>.delayed(const Duration(milliseconds: 3800));
        return await _finish(true);
      }
      final me = ref.read(authStateProvider).session;
      final r = await payOnline(api, ref.read(paymentCheckoutProvider), lastOrderId!,
          description: '${tr('Order')} #${orderShortId(lastOrderId!)}',
          contact: me?.mobile,
          email: me?.email, started: (p) {
        _paymentId = p.id;
        if (!mounted) return;
        setState(() {
          _payment = p;
          if (p.amountPaise != null) _amount = paiseText(p.amountPaise!);
        });
      });
      if (!mounted) return;
      switch (r.outcome) {
        case PayOutcome.paid:
          return await _finish(true);
        case PayOutcome.failed:
          return await _finish(false, reason: r.reason);
        case PayOutcome.cancelled:
          return await _finish(false, cancelled: true);
        case PayOutcome.pending:
          // Older servers: open the UPI app the gateway names. The test-mode
          // gateway ("fake") has no real UPI payee: don't open a UPI app.
          final intent = r.payment?.upiIntent;
          if (intent != null && r.payment?.provider != 'fake' && !(r.payment?.razorpay ?? false)) {
            await launchUrl(Uri.parse(intent), mode: LaunchMode.externalApplication);
          }
          setState(() => _waiting = true);
          _poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
      }
    } catch (e, st) {
      reportError(e, st, 'payment');
      _finish(false, reason: friendlyError(e));
    }
  }

  /// Asks the server how the payment stands.
  Future<void> _check() async {
    final id = _paymentId;
    if (id == null || _settled) return;
    try {
      final p = PaymentInfo.fromJson(await ref.read(apiClientProvider).getMap('/payments/$id'));
      if (p.paid) {
        _finish(true);
      } else if (p.failed) {
        _finish(false, reason: p.failureReason);
      }
    } catch (_) {
      // Offline for a moment: the next tick tries again.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _finish(bool ok, {bool cancelled = false, String? reason}) async {
    if (_settled || !mounted) return;
    _settled = true;
    _poll?.cancel();
    if (!ok) {
      HapticFeedback.heavyImpact();
      lastPayOutcome = cancelled ? PayOutcome.cancelled : PayOutcome.failed;
      lastPayReason = reason;
      ref.invalidate(orderProvider(payOrderId ?? lastOrderId ?? ''));
      replace(context, 'PaymentFailed');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _step = 2);
    lastPayOutcome = PayOutcome.paid;
    dataVersion.value++;
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    replace(context, 'RxPlaced');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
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
              gradient: const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [kWhite16, kWhite05]),
              border: Border.all(color: kWhite20),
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
              color: kWhite10,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: kWhite22),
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
    final live = !ref.watch(sampleModeProvider);
    final mark = live ? '₹' : _mark;
    final hint = !live
        ? 'Open $_app and approve the request.'
        : _waiting
            ? 'Waiting for the bank to confirm the payment.'
            : (_payment?.razorpay ?? false)
                ? 'Finish paying in the secure payment window.'
                : 'Starting a secure payment…';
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
            border: done ? null : Border.all(color: active ? Colors.white : kWhite30, width: active ? 2 : 1.5),
            boxShadow: active ? [sh(0, 0, 0, kWhite12, spread: 5)] : const [],
          ),
          child: Center(
              child: done
                  ? const Icon(Icons.check_rounded, size: 16, color: kSapphire)
                  : T('${i + 1}', size: 13, w: 800, color: active ? Colors.white : const Color(0xFF9FB0C8))),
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
          backgroundColor: kNavyDeep,
          body: Stack(children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.4, -0.8),
                    radius: 1.2,
                    colors: [kAzure, kSapphire, kNavyDeep],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
            ),
            glow(top: top + 420, left: -130, size: 360, color: kAzureBright55),
            glow(top: top + 560, right: -140, size: 380, color: kTeal35),
            Positioned(
              top: top + 110,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 380,
                  height: 360,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [kHalo32, kHalo00])),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 22, 20, bottom > 0 ? bottom : 26),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _chip('k6f360d', !live ? 'Secured by UPI' : ((_payment?.razorpay ?? false) ? 'Secured by Razorpay' : 'Secure payment')),
                  if (!live || _waiting) _chip('k0f2d21', mm),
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
                                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kWhite35, width: 1.5))),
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
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(40), boxShadow: [sh(0, 16, 40, kShade30)]),
                          child: _glass(
                            radius: 40,
                            child: Center(
                              child: Container(
                                width: 76,
                                height: 76,
                                decoration: BoxDecoration(
                                    color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: [sh(0, 10, 24, kShade30)]),
                                child: Center(child: T(mark, size: mark.length > 3 ? 17 : (live ? 30 : 21), w: 800, color: kPayBlue)),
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
                    color: kTeal14,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: kTeal35),
                  ),
                  child: const Row(
                      mainAxisSize: MainAxisSize.min, children: [T('PAYING SARVAMED', size: 12, w: 800, ls: 0.08, color: kTealHi)]),
                ),
                const SizedBox(height: 12),
                T(_amount, size: 48, w: 800, lh: 1, ls: -0.04, color: Colors.white),
                const SizedBox(height: 10),
                SizedBox(
                  width: 300,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: T(
                      _step >= 2 ? 'Payment approved. Placing your order…' : hint,
                      key: ValueKey(_step),
                      size: 15,
                      lh: 1.5,
                      color: kOnDarkHi,
                      align: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: [sh(0, 16, 40, kShade30)]),
                  child: _glass(
                    padding: const EdgeInsets.all(18),
                    child: VStack(gap: 14, [
                      step(0, live ? 'Payment started' : 'Request sent to ananya@okhdfc'),
                      step(1, live ? 'Pay in the secure window' : 'Approve in $_app'),
                      step(2, 'Confirming your order'),
                    ]),
                  ),
                ),
                const Spacer(),
                const T('Please don’t close the app', size: 13, color: kOnDark),
                const SizedBox(height: 2),
                Tap(
                  onTap: () async {
                    final ok =
                        await confirm(context, 'Cancel payment?', 'Your cart stays as it is.', ok: 'Cancel payment', destructive: true);
                    if (ok && context.mounted) {
                      _settled = true;
                      _poll?.cancel();
                      lastPayOutcome = PayOutcome.cancelled;
                      lastPayReason = null;
                      replace(context, 'PaymentFailed');
                    }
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
}
