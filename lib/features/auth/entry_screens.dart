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

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 5400), _leave);
  }

  void _leave() {
    _t?.cancel();
    if (!mounted) return;
    context.go(ref.read(authStateProvider).signedIn ? '/home' : '/login');
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DcScreen(name: 'SplashSwara', onHref: (_, __) => _leave());
  }
}

/// Sign-in: the design's carousel and mobile-number sheet.
class LoginGate extends ConsumerStatefulWidget {
  const LoginGate({super.key});

  @override
  ConsumerState<LoginGate> createState() => _LoginGateState();
}

class _LoginGateState extends ConsumerState<LoginGate> {
  Timer? _t;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    dcLoginSlide = 0;
    dcLoginVisit = 0;
    dcLoginHold = false;
    dcFieldText[phoneFieldKey] = '';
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
    super.dispose();
  }

  Future<void> _getOtp(BuildContext context) async {
    if (_busy) return;
    final mobile = MobileNumber.normalize(dcFieldText[phoneFieldKey] ?? '');
    if (mobile == null) {
      dcToast(context, 'Enter a valid 10-digit mobile number');
      return;
    }
    _busy = true;
    try {
      await ref.read(authRepositoryProvider).requestOtp(mobile);
      dcLoginMobile = mobile;
      dcFieldText[otpFieldKey] = '';
      if (context.mounted) context.push('/otp');
    } catch (e) {
      if (context.mounted) dcToast(context, friendlyError(e));
    } finally {
      _busy = false;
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

  @override
  Widget build(BuildContext context) {
    return _SwipeSlides(child: DcScreen(
      name: 'AnimLogin',
      keyboardAware: true,
      actions: {
        'Get OTP': _getOtp,
        'Change language': (c) => dcNavigate(c, 'Language.dc.html'),
        for (var i = 1; i <= 4; i++)
          'Show slide $i': (_) {
            dcLoginSlide = i - 1;
            dcLoginVisit++;
            dcLoginHold = true;
            dcDataVersion.value++;
          },
      },
      onHref: (ctx, href) {
        if (href.startsWith('AnimSuccess')) _google(ctx);
      },
    ));
  }
}

/// The six-box code entry.
class OtpGate extends ConsumerStatefulWidget {
  const OtpGate({super.key});

  @override
  ConsumerState<OtpGate> createState() => _OtpGateState();
}

class _OtpGateState extends ConsumerState<OtpGate> {
  Timer? _t;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  Future<void> _verify(BuildContext context) async {
    if (_busy) return;
    final code = dcFieldText[otpFieldKey] ?? '';
    if (code.length != 6) {
      dcToast(context, 'Enter the 6-digit code');
      return;
    }
    _busy = true;
    try {
      final session = await ref.read(authRepositoryProvider).verifyOtp(dcLoginMobile, code);
      ref.read(authStateProvider).signIn(session);
      if (context.mounted) context.go('/s/AnimSuccess');
    } catch (e) {
      if (context.mounted) dcToast(context, friendlyError(e));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return _SwipeSlides(child: DcScreen(
      name: 'AnimLoginOtp',
      keyboardAware: true,
      actions: {
        'Change number': (c) => c.go('/login'),
        'Change language': (c) => dcNavigate(c, 'Language.dc.html'),
        'Change': (c) => c.go('/login'),
        for (var i = 1; i <= 4; i++)
          'Show slide $i': (_) {
            dcLoginSlide = i - 1;
            dcLoginVisit++;
            dcLoginHold = true;
            dcDataVersion.value++;
          },
      },
      onHref: (ctx, href) {
        if (href.startsWith('AnimSuccess')) _verify(ctx);
      },
    ));
  }
}

/// Lets the walkthrough above the sheet be swiped left and right.
class _SwipeSlides extends StatelessWidget {
  const _SwipeSlides({required this.child});

  final Widget child;

  void _go(int by) {
    dcLoginSlide = (dcLoginSlide + by + 4) % 4;
    dcLoginVisit++;
    dcDataVersion.value++;
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(
          top: top + 76,
          left: 0,
          right: 0,
          height: 300,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v < -150) _go(1);
              if (v > 150) _go(-1);
            },
          ),
        ),
      ],
    );
  }
}
