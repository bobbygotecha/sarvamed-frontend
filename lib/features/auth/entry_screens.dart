import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import '../../dc/dc_bindings.dart' show dcDataVersion;
import '../../dc/dc_entry.dart';
import '../../dc/dc_interact.dart' show dcToast;
import '../../dc/dc_screen.dart';
import '../../dc/dc_widgets.dart' show dcFieldText;
import 'auth_controller.dart';

/// The brand moment (the design's own animation), then on to sign-in or home.
class SplashGate extends ConsumerStatefulWidget {
  const SplashGate({super.key});

  @override
  ConsumerState<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends ConsumerState<SplashGate> {
  Timer? _t;
  final List<Timer> _beats = [];

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 5400), _leave);
    // a tap for each beat of the animation: Swara lands, the pill closes, the words arrive
    void beat(int ms, VoidCallback f) => _beats.add(Timer(Duration(milliseconds: ms), f));
    beat(950, HapticFeedback.lightImpact);
    beat(1300, HapticFeedback.selectionClick);
    beat(2050, HapticFeedback.mediumImpact);
    beat(2600, HapticFeedback.lightImpact);
    beat(3200, HapticFeedback.selectionClick);
    beat(5200, HapticFeedback.lightImpact);
  }

  void _leave() {
    _t?.cancel();
    if (!mounted) return;
    context.go(ref.read(authStateProvider).signedIn ? '/home' : '/login');
  }

  @override
  void dispose() {
    _t?.cancel();
    for (final b in _beats) {
      b.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DcScreen(name: 'SplashSwara', onHref: (_, __) => _leave());
  }
}

/// Sign-in: the design's carousel with a mobile-number sheet that turns into
/// the six-box code sheet in place.
class LoginGate extends ConsumerStatefulWidget {
  const LoginGate({super.key});

  @override
  ConsumerState<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends ConsumerState<LoginGate> {
  Timer? _t;

  /// Holds the keyboard open while the phone field is swapped for the code field,
  /// so it doesn't drop and come back in the middle of the transition.
  final FocusNode _keep = FocusNode();

  @override
  void initState() {
    super.initState();
    dcLoginSlide = 0;
    dcLoginVisit = 0;
    dcLoginHold = false;
    dcLoginStep = 'phone';
    dcLoginSending = false;
    dcLoginDir = null;
    dcFieldText[phoneFieldKey] = '';
    dcFieldText[otpFieldKey] = '';
    DcScreen.load('AnimLoginOtp').then((n) => dcOtpSource = n);
    _restartTimer();
  }

  void _restartTimer() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(milliseconds: 3800), (_) {
      if (dcLoginHold) return;
      dcLoginSlide = (dcLoginSlide + 1) % 4;
      dcLoginVisit++;
      dcDataVersion.value++;
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _keep.dispose();
    super.dispose();
  }

  Future<void> _getOtp(BuildContext context) async {
    if (dcLoginSending) return;
    final mobile = MobileNumber.normalize(dcFieldText[phoneFieldKey] ?? '');
    if (mobile == null) {
      HapticFeedback.mediumImpact();
      dcToast(context, 'Enter a valid 10-digit mobile number');
      return;
    }
    dcLoginSending = true;
    dcDataVersion.value++;
    try {
      // the design shows "Sending code…" for a moment
      await Future.wait([
        ref.read(authRepositoryProvider).requestOtp(mobile),
        Future<void>.delayed(const Duration(milliseconds: 750)),
      ]);
      dcLoginMobile = mobile;
      dcFieldText[otpFieldKey] = '';
      if (FocusManager.instance.primaryFocus?.hasFocus ?? false) _keep.requestFocus();
      dcLoginSending = false;
      dcLoginStep = 'otp';
      dcLoginDir = 'fwd';
      dcLoginDirRun++;
      HapticFeedback.selectionClick();
    } catch (e) {
      dcLoginSending = false;
      if (context.mounted) dcToast(context, friendlyError(e));
    }
    dcDataVersion.value++;
  }

  void _backToPhone() {
    dcLoginStep = 'phone';
    dcLoginDir = 'back';
    dcLoginDirRun++;
    dcFieldText[otpFieldKey] = '';
    dcDataVersion.value++;
  }

  Future<void> _resend(BuildContext context) async {
    try {
      await ref.read(authRepositoryProvider).requestOtp(dcLoginMobile);
      if (context.mounted) dcToast(context, 'We sent you a new code');
    } catch (e) {
      if (context.mounted) dcToast(context, friendlyError(e));
    }
  }

  Future<void> _google(BuildContext context) async {
    try {
      await ref.read(authRepositoryProvider).requestOtp('9876543210');
      final session = await ref.read(authRepositoryProvider).verifyOtp('9876543210', '123456');
      ref.read(authStateProvider).signIn(session);
      if (context.mounted) context.go('/s/AnimSuccess');
    } catch (e) {
      if (context.mounted) dcToast(context, friendlyError(e));
    }
  }

  Future<void> _verify(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final code = dcFieldText[otpFieldKey] ?? '';
    if (code.length != 6) {
      HapticFeedback.mediumImpact();
      dcToast(context, 'Enter the 6-digit code');
      return;
    }
    try {
      final session = await ref.read(authRepositoryProvider).verifyOtp(dcLoginMobile, code);
      ref.read(authStateProvider).signIn(session);
      HapticFeedback.mediumImpact();
      if (context.mounted) context.go('/s/AnimSuccess');
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (context.mounted) dcToast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned(
        left: -20,
        top: 0,
        width: 1,
        height: 1,
        child: Material(
          type: MaterialType.transparency,
          child: TextField(focusNode: _keep, keyboardType: TextInputType.number),
        ),
      ),
      Positioned.fill(child: _slides(context)),
    ]);
  }

  Widget _slides(BuildContext context) {
    return _SwipeSlides(
      onChange: (to) {
        dcLoginSlide = to;
        dcLoginVisit++;
        dcLoginHold = true;
        dcDataVersion.value++;
        _restartTimer();
      },
      child: DcScreen(
        name: 'AnimLogin',
        keyboardAware: true,
        actions: {
          'Get OTP': _getOtp,
          'Sending code…': (_) {},
          'Change language': (c) => dcNavigate(c, 'Language.dc.html'),
          'Change number': (_) => _backToPhone(),
          'Change': (_) => _backToPhone(),
          'Resend code': _resend,
          for (var i = 1; i <= 4; i++)
            'Show slide $i': (_) {
              dcLoginSlide = i - 1;
              dcLoginVisit++;
              dcLoginHold = true;
              dcDataVersion.value++;
            },
        },
        onHref: (ctx, href) {
          if (!href.startsWith('AnimSuccess')) return;
          if (dcLoginStep == 'otp') {
            _verify(ctx);
          } else {
            _google(ctx);
          }
        },
      ),
    );
  }
}

/// Lets the walkthrough above the sheet be swiped, as in the design: a drag
/// of 30 or more moves one slide, and the ends stay put.
class _SwipeSlides extends StatefulWidget {
  const _SwipeSlides({required this.child, required this.onChange});

  final Widget child;
  final void Function(int slide) onChange;

  @override
  State<_SwipeSlides> createState() => _SwipeSlidesState();
}

class _SwipeSlidesState extends State<_SwipeSlides> {
  double _dx = 0;

  void _end(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    var by = 0;
    if (_dx <= -30 || v < -300) by = 1;
    if (_dx >= 30 || v > 300) by = -1;
    _dx = 0;
    if (by == 0) return;
    final to = (dcLoginSlide + by).clamp(0, 3);
    if (to == dcLoginSlide) return;
    HapticFeedback.selectionClick();
    widget.onChange(to);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned(
          top: top + 64,
          left: 0,
          right: 0,
          height: 320,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => _dx = 0,
            onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
            onHorizontalDragEnd: _end,
          ),
        ),
      ],
    );
  }
}
