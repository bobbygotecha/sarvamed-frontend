import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_auth/smart_auth.dart';

import '../../core/data/api_exception.dart';
import '../../core/live_config.dart';
import '../../core/mobile_number.dart';
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/auth_repository.dart';
import '../../features/auth/apple_auth.dart';
import '../../features/auth/google_auth.dart';
import '../../features/auth/warm_up.dart';
import '../kit/brand_logo.dart';
import '../kit/kit.dart';
import '../kit/scenes.dart';
import '../nav.dart';
import 'onboarding.dart' show finishOnboarding, permissionsAskedKey;

/// One walkthrough slide: picture, its inset, halo colour, kicker, title,
/// line, and the two badges.
typedef _Slide = (String, double, Color, String, String, String, (String, Color, String), (String, Color, String));

/// The walkthrough. Its words describe what the app does for anyone, with
/// no sample people in them (they show on the live sign-in screen).
const List<_Slide> _slides = [
  (
    '0f1636888968f5598bd34f1d4a8e7a8d.webp',
    0.0,
    kIce,
    'PHARMACY',
    'Snap your prescription',
    'A licensed pharmacist checks every order before it ships.',
    ('k22a56f', kGreen, 'Pharmacist verified'),
    ('kb2700f', kAzure, 'Delivered today')
  ),
  (
    '1ec47475548323b75d27266c4e35b9b1.webp',
    0.0,
    Color(0xFFDDEDEC),
    'FAMILY CARE',
    'Care for the whole family',
    'Refills and reports for everyone you care for, in one place.',
    ('kc15714', kAzure, 'Refill reminders'),
    ('k46a840', kGreen, 'Reports in one place')
  ),
  (
    '7879705a696870cf447ebb4e7d145a89.webp',
    28.0,
    Color(0xFFE3E6F8),
    'DOCTORS',
    'See a doctor in minutes',
    'Video consults with specialists, e‑prescription included.',
    ('kdb2f1a', kGreen, 'Doctors online'),
    ('k46a840', kAzure, 'E‑prescription sent')
  ),
  (
    '84191ce81e621071d2237e75410d9a23.webp',
    24.0,
    Color(0xFFE6EEF6),
    'LAB TESTS',
    'Lab tests at home',
    'Book a sample pickup and get results right in the app.',
    ('k2fdc26', Color(0xFFB4532A), 'Pickup at home'),
    ('kb2700f', kAzure, 'Results in the app')
  ),
];

/// Sign-in: the walkthrough carousel above a frosted sheet that turns from
/// the mobile number into the six-box code in place.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with TickerProviderStateMixin {
  final _page = PageController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _phoneFocus = FocusNode();
  final _codeFocus = FocusNode();
  late final AnimationController _dash = AnimationController(vsync: this, duration: const Duration(milliseconds: 3800));
  int _slide = 0;

  /// The slides for parts of the app that are live: doctors and lab tests
  /// show once the server switches them on (sample data shows all).
  List<_Slide> get _shown {
    final c = ref.read(liveConfigProvider);
    return [
      for (final sl in _slides)
        if (switch (sl.$4) { 'DOCTORS' => c.on(Feature.doctorConsults), 'LAB TESTS' => c.on(Feature.labTests), _ => true }) sl
    ];
  }
  bool _otp = false;
  bool _sending = false;
  bool _verifying = false;
  String _mobile = '';
  int _resendIn = 30;
  int _wait = 30; // seconds the server asks us to wait between codes
  int? _len; // digits in the code; null when the server doesn't say
  String? _social; // 'google' or 'apple' while that sign-in is open
  LoginMethod? _last; // the method used last time
  double _sheetH = 460;
  Timer? _resendT;

  @override
  void initState() {
    super.initState();
    _codeFocus.addListener(() => setState(() {}));
    _phoneFocus.addListener(() => setState(() {}));
    final kv = ref.read(keyValueStoreProvider);
    _last = LoginMethod.values.where((m) => m.name == kv.getString(_lastKey)).firstOrNull;
    _restorePending();
    // The walkthrough pictures are ready before they slide in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final sl in _slides) {
        precacheImage(AssetImage('assets/images/blobs/${sl.$1}'), context);
      }
    });
    if (!motionOff) {
      _dash.addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) _go((_slide + 1) % _shown.length);
      });
      _dash.forward();
    }
  }

  @override
  void dispose() {
    _page.dispose();
    _phone.dispose();
    _code.dispose();
    _phoneFocus.dispose();
    _codeFocus.dispose();
    _dash.dispose();
    _resendT?.cancel();
    if (_smsOn) {
      try {
        SmartAuth.instance.removeUserConsentApiListener();
      } catch (_) {}
    }
    super.dispose();
  }

  void _go(int i) {
    if (!_page.hasClients) return;
    _page.animateToPage(i, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
  }

  void _onPage(int i) {
    setState(() => _slide = i);
    if (!motionOff) _dash.forward(from: 0);
  }

  static const _lastKey = 'last_login_method';
  static const _pendingKey = 'pending_otp';
  bool _smsOn = false;

  /// How many digits to wait for: the server's word, else 6 on sample data
  /// and "4 or more" on a server that doesn't say (its test code has 4).
  int get _need => _len ?? (ref.read(sampleModeProvider) ? 6 : 4);
  int get _boxes => _len ?? 6;

  Future<void> _getOtp() async {
    if (_sending) return;
    final mobile = MobileNumber.normalize(_phone.text);
    if (mobile == null) {
      HapticFeedback.mediumImpact();
      toast(context, 'Enter a valid 10-digit mobile number');
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _sending = true);
    try {
      final sent = await ref.read(authRepositoryProvider).requestOtp(mobile);
      if (!mounted) return;
      _mobile = mobile;
      _opened(sent);
      _code.clear();
      HapticFeedback.selectionClick();
      setState(() {
        _sending = false;
        _otp = true;
      });
      _startResend();
      WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
      _listenSms();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      toast(context, friendlyError(e));
    }
  }

  /// Remembers what the server said about the code, and keeps it for a few
  /// minutes in case the app is closed before the code is typed.
  void _opened(OtpSent sent) {
    _wait = sent.resendIn;
    _len = sent.length;
    if (ref.read(sampleModeProvider) || sent.requestId.isEmpty) return;
    ref.read(keyValueStoreProvider).setString(
        _pendingKey,
        jsonEncode({
          'mobile': _mobile,
          'requestId': sent.requestId,
          'at': DateTime.now().millisecondsSinceEpoch,
          'wait': sent.resendIn,
          'len': sent.length,
        }));
  }

  void _clearPending() => ref.read(keyValueStoreProvider).remove(_pendingKey);

  /// Back to the code step when the app was closed within 5 minutes of
  /// sending a code.
  void _restorePending() {
    if (ref.read(sampleModeProvider)) return;
    try {
      final raw = ref.read(keyValueStoreProvider).getString(_pendingKey);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final age = DateTime.now().millisecondsSinceEpoch - (j['at'] as int);
      if (age > const Duration(minutes: 5).inMilliseconds || MobileNumber.normalize('${j['mobile']}') == null) {
        _clearPending();
        return;
      }
      ref.read(authRepositoryProvider).resume('${j['requestId']}');
      _mobile = '${j['mobile']}';
      _wait = (j['wait'] as int?) ?? 30;
      _len = j['len'] as int?;
      _otp = true;
      _resendIn = (_wait - age ~/ 1000).clamp(0, _wait);
      if (_resendIn > 0 && !motionOff) {
        _resendT = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) return;
          setState(() => _resendIn--);
          if (_resendIn <= 0) t.cancel();
        });
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _codeFocus.requestFocus();
        _listenSms();
      });
    } catch (_) {
      _clearPending();
    }
  }

  /// Android: the phone offers the code from the SMS (the person taps Allow
  /// once). iOS suggests it above the keyboard on its own.
  Future<void> _listenSms() async {
    if (!Platform.isAndroid || motionOff || _smsOn) return;
    _smsOn = true;
    try {
      final res = await SmartAuth.instance.getSmsWithUserConsentApi();
      _smsOn = false;
      if (!mounted || !_otp || !res.hasData) return;
      final digits = (res.requireData.code ?? '').replaceAll(RegExp(r'\D'), '');
      if (digits.length < 4) return;
      _code.text = digits.substring(0, digits.length < _boxes ? digits.length : _boxes);
      setState(() {});
      if (_code.text.length >= _need) _verify();
    } catch (_) {
      _smsOn = false;
    }
  }

  void _startResend() {
    _resendT?.cancel();
    _resendIn = _wait;
    if (motionOff) return;
    _resendT = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  void _change() {
    HapticFeedback.selectionClick();
    _resendT?.cancel();
    _clearPending();
    setState(() => _otp = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _phoneFocus.requestFocus());
  }

  Future<void> _resend({DeliverVia via = DeliverVia.sms}) async {
    if (_resendIn > 0) return;
    try {
      final sent = await ref.read(authRepositoryProvider).requestOtp(_mobile, via: via, resend: true);
      if (!mounted) return;
      _opened(sent);
      _code.clear();
      _startResend();
      toast(context, via == DeliverVia.whatsapp ? 'We sent the code on WhatsApp' : 'We sent you a new code');
      _listenSms();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _verify() async {
    if (_verifying) return;
    if (_code.text.length < _need) {
      HapticFeedback.mediumImpact();
      toast(context, _len == null ? 'Enter the code' : 'Enter the $_len-digit code');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _verifying = true);
    try {
      final session = await ref.read(authRepositoryProvider).verifyOtp(_mobile, _code.text);
      _clearPending();
      await _signedIn(session, LoginMethod.otp);
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() => _verifying = false);
      toast(context, friendlyError(e));
      // A wrong or expired code: start the boxes over so the next try is clean.
      final code = e is ApiException ? e.code : '';
      if (code == 'invalid_otp' || code == 'otp_expired') {
        _code.clear();
        if (code == 'otp_expired') _resendIn = 0;
        setState(() {});
        WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
      }
    }
  }

  Future<void> _google() => _signInWith('google', () async {
        final sample = ref.read(appConfigProvider).useSampleData;
        final token = sample ? 'sample' : await ref.read(googleIdTokenProvider)();
        if (token == null) return null; // closed the Google sheet
        return ref.read(authRepositoryProvider).signInWithGoogle(token);
      }, LoginMethod.google);

  Future<void> _apple() => _signInWith('apple', () async {
        final sample = ref.read(appConfigProvider).useSampleData;
        final c = sample ? const AppleCredential(identityToken: 'sample') : await ref.read(appleCredentialProvider)();
        if (c == null) return null; // closed the Apple sheet
        return ref.read(authRepositoryProvider).signInWithApple(c.identityToken, authorizationCode: c.authorizationCode, fullName: c.fullName);
      }, LoginMethod.apple);

  Future<void> _signInWith(String id, Future<AuthSession?> Function() run, LoginMethod method) async {
    if (_social != null || _verifying) return;
    setState(() => _social = id);
    try {
      final session = await run();
      if (session == null) {
        if (mounted) setState(() => _social = null);
        return;
      }
      await _signedIn(session, method);
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() => _social = null);
      toast(context, friendlyError(e));
    }
  }

  /// Keeps the session, remembers how the person signed in, starts loading
  /// Home, and goes to the details step or straight in.
  Future<void> _signedIn(AuthSession session, LoginMethod method) async {
    await ref.read(keyValueStoreProvider).setString(_lastKey, method.name);
    await ref.read(authStateProvider).signIn(session);
    HapticFeedback.mediumImpact();
    if (!mounted) return;
    if (!ref.read(sampleModeProvider)) warmHome(ProviderScope.containerOf(context, listen: false));
    // New or incomplete account: permissions (once) -> profile (prefilled) -> family -> home.
    final asked = ref.read(keyValueStoreProvider).getString(permissionsAskedKey) == '1';
    context.go(!session.needsDetails ? '/home' : (asked ? '/s/Profile' : '/s/OnboardPermissions'));
  }

  String get _pretty => _mobile.length == 10 ? '+91 ${_mobile.substring(0, 5)} ${_mobile.substring(5)}' : '+91 $_mobile';

  @override
  Widget build(BuildContext context) {
    ref.watch(liveConfigProvider); // the slides follow the feature switches
    final top = MediaQuery.paddingOf(context).top;
    final kb = MediaQuery.viewInsetsOf(context).bottom;
    final open = kb > 0;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: kBg,
          resizeToAvoidBottomInset: false,
          body: Stack(children: [
            const SoftBackdrop(centerY: 0.28, lowGlowTop: 420),
            Positioned(
              top: top + 120,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                    width: 360,
                    height: 320,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [kWhite95, kWhite00]))),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: (_sheetH - 36 + kb).clamp(0, double.infinity),
              child: Column(children: [
                SizedBox(height: top + 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: SizedBox(
                    height: 44,
                    child: Row(children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        child: _otp
                            ? IconBtn('kb9f58a', key: const ValueKey('b'), label: 'Change number', onTap: _change)
                            : const Sv('k575d5d', key: ValueKey('l'), w: 91.8, h: 30),
                      ),
                      const Spacer(),
                      Tap(
                        scale: 0.95,
                        onTap: () => go(context, 'Language'),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
                          decoration: BoxDecoration(
                            color: kWhite80,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white),
                            boxShadow: [sh(0, 6, 16, kInk07)],
                          ),
                          child: const Row(children: [
                            Sv('k7ca857', size: 15, color: kInk2),
                            SizedBox(width: 6),
                            T('English · हिन्दी', size: 13, w: 600, color: kInk2)
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
                Expanded(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: open ? 0 : 1,
                    // Only the illustration shrinks on short screens; the words keep their size.
                    child: LayoutBuilder(builder: (context, c) {
                      const gap = 46.0; // the sheet's rounded top overlaps the last 36pt
                      final art = ((c.maxHeight - 108 - 36 - gap) / 184).clamp(0.75, 1.0);
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: MediaQuery.sizeOf(context).width,
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            SizedBox(
                              height: 184 * art + 108,
                              child: PageView.builder(
                                controller: _page,
                                onPageChanged: _onPage,
                                itemCount: _shown.length,
                                itemBuilder: (_, i) => _slideView(i, art),
                              ),
                            ),
                            const SizedBox(height: 16),
                            AnimatedBuilder(
                              animation: _dash,
                              builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                for (var i = 0; i < _shown.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 6),
                                  Semantics(
                                    button: true,
                                    label: tr('Show slide ${i + 1}'),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        _go(i);
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(2),
                                          child: Container(
                                            width: 26,
                                            height: 4,
                                            color: const Color(0xFFD3DCE8),
                                            alignment: Alignment.centerLeft,
                                            child: FractionallySizedBox(
                                              widthFactor: i < _slide ? 1 : (i == _slide ? (motionOff ? 1 : _dash.value) : 0),
                                              child: Container(color: kCareTeal),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ]),
                            ),
                            const SizedBox(height: gap),
                          ]),
                        ),
                      );
                    }),
                  ),
                ),
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.only(bottom: kb),
                child: _Measure(
                    onSize: (h) {
                      if ((h - _sheetH).abs() > 1) setState(() => _sheetH = h);
                    },
                    child: _sheet(open)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _badge((String, Color, String) b) => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 6, 11, 6),
            decoration: BoxDecoration(color: kWhite92, borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: b.$2),
                  child: Center(child: Sv(b.$1, size: 13, color: Colors.white))),
              const SizedBox(width: 7),
              T(b.$3, size: 12, w: 700),
            ]),
          ),
        ),
      );

  Widget _slideView(int i, double art) {
    final s = _shown[i];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
              width: 334,
              child: Column(children: [
                SizedBox(
                  width: 334,
                  height: 184 * art,
                  child: FittedBox(
                    child: SizedBox(
                      width: 334,
                      height: 184,
                      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                        Container(
                            width: 214,
                            height: 214,
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kSapphire10))),
                        Container(
                          width: 164,
                          height: 164,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(center: const Alignment(0, -0.4), colors: [Colors.white, s.$3]),
                            border: Border.all(color: Colors.white),
                            boxShadow: [sh(0, 18, 40, kSapphire14)],
                          ),
                        ),
                        Bob(dy: 6, child: Padding(padding: EdgeInsets.all(s.$2), child: img(s.$1, w: 168 - 2 * s.$2, h: 168 - 2 * s.$2))),
                        Positioned(left: 0, top: 30, child: Bob(dy: 4, ms: 3000, rotate: 0, child: _badge(s.$7))),
                        Positioned(right: 0, bottom: 10, child: Bob(dy: 4, ms: 3600, rotate: 0, child: _badge(s.$8))),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                T(s.$4, size: 11, w: 800, ls: 0.14, color: kTealText),
                const SizedBox(height: 5),
                T(s.$5, size: 22, w: 800, ls: -0.02),
                const SizedBox(height: 5),
                SizedBox(width: 300, child: T(s.$6, size: 14, lh: 1.45, color: kSub, align: TextAlign.center)),
              ]))),
    );
  }

  Widget _sheet(bool open) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(24, _otp ? 28 : 30, 24, open ? 16 : (bottom > 0 ? bottom + 8 : 30)),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            gradient: const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [kWhite92, kWhite78]),
            border: const Border(
                top: BorderSide(color: Colors.white), left: BorderSide(color: Colors.white), right: BorderSide(color: Colors.white)),
            boxShadow: [sh(0, -18, 40, kInk10)],
          ),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
              transitionBuilder: (child, a) {
                final fwd = (child.key == const ValueKey('otp')) == _otp;
                final dx = fwd ? 0.12 : -0.12;
                return FadeTransition(
                  opacity: a,
                  child: SlideTransition(position: Tween(begin: Offset(_otp ? dx : -dx, 0), end: Offset.zero).animate(a), child: child),
                );
              },
              child: _otp
                  ? KeyedSubtree(key: const ValueKey('otp'), child: _otpStep())
                  : KeyedSubtree(key: const ValueKey('phone'), child: _phoneStep(open)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider() => const Row(children: [
        Expanded(child: Divider(color: kChipLine, height: 1)),
        Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: T('or', size: 13, w: 600, color: kSub)),
        Expanded(child: Divider(color: kChipLine, height: 1)),
      ]);

  /// Google, and Apple on iOS, always in the same order; the one used last gets a tag.
  Widget _socialButtons() {
    final items = <(LoginMethod, Widget)>[
      (LoginMethod.google, _socialBtn(LoginMethod.google)),
      if (appleSignInAvailable) (LoginMethod.apple, _socialBtn(LoginMethod.apple)),
    ];
    return Column(children: [
      for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 10), items[i].$2],
    ]);
  }

  Widget _socialBtn(LoginMethod m) {
    final apple = m == LoginMethod.apple;
    final busy = _social == m.name;
    final fg = apple ? Colors.white : kInk;
    return Tap(
      scale: 0.98,
      onTap: apple ? _apple : _google,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
            color: apple ? Colors.black : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: apple ? Colors.black : kBorderStrong)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
              width: 28,
              height: 28,
              child: Center(
                  child: busy
                      ? SizedBox(width: 18, height: 18, child: CupertinoActivityIndicator(color: fg, radius: 8))
                      : (apple ? const Icon(Icons.apple, size: 22, color: Colors.white) : const Sv('ke9e14b', size: 16)))),
          const SizedBox(width: 12),
          Flexible(child: T(apple ? 'Continue with Apple' : 'Continue with Google', size: 16, w: 700, maxLines: 1, color: fg)),
          if (_last == m) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: apple ? Colors.white24 : kField, borderRadius: BorderRadius.circular(999)),
              child: T('Last used', size: 11, w: 700, color: apple ? Colors.white : kSub),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _phoneStep(bool open) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const Rt([R('Sign in with your '), R('mobile number', w: 700, color: kInk), R('. We\'ll send you a one-time password.')],
          size: 15, lh: 1.55, color: kBody),
      const SizedBox(height: 22),
      Row(children: [
        const T('Mobile number', size: 13, w: 700, color: kInk2),
        if (_last == LoginMethod.otp) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(999)),
            child: const T('Last used', size: 11, w: 700, color: kSub),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: kField,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _phoneFocus.hasFocus ? kSapphire : kBorderStrong, width: _phoneFocus.hasFocus ? 1.5 : 1),
        ),
        child: Row(children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), boxShadow: [sh(0, 1, 3, kInk08)]),
            child: const Row(children: [Sv('kf576d6', w: 18, h: 12), SizedBox(width: 6), T('+91', size: 15, w: 700, color: kSapphire)]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                scrollPadding: kFieldScrollPadding,
                controller: _phone,
                focusNode: _phoneFocus,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                onTap: () => setState(() {}),
                onChanged: (v) {
                  setState(() {});
                  if (v.length == 10) HapticFeedback.selectionClick();
                },
                onSubmitted: (_) => _getOtp(),
                cursorColor: kSapphire,
                style: ts(size: 17, w: 600, ls: 0.04),
                decoration: InputDecoration.collapsed(hintText: '98765 43210', hintStyle: ts(size: 17, w: 600, ls: 0.04, color: kFaint)),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: _sending
            ? const _Sending(key: ValueKey('s'))
            : PrimaryButton('Get OTP', key: const ValueKey('g'), trailingArrow: true, onTap: _getOtp),
      ),
      if (!open) ...[
        const SizedBox(height: 18),
        _divider(),
        const SizedBox(height: 18),
        _socialButtons(),
        const SizedBox(height: 30),
        const Rt([
          R('By continuing you agree to our '),
          R('Terms', w: 700, color: kInk),
          R(' and '),
          R('Privacy Policy', w: 700, color: kInk),
          R('.')
        ], size: 13, lh: 1.5, color: kSub, align: TextAlign.center),
      ],
    ]);
  }

  Widget _otpStep() {
    final code = _code.text;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      FadeIn(dy: 10, ms: 380, child: const T('Enter the code', size: 28, w: 800, lh: 1.15, ls: -0.02)),
      const SizedBox(height: 8),
      FadeIn(
        delay: const Duration(milliseconds: 60),
        dy: 10,
        ms: 380,
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Rt([R(_len == null ? 'We sent a code to ' : 'We sent a $_len-digit code to '), R(_pretty, w: 700, color: kInk), const R('. ')], size: 15, lh: 1.5, color: kBody),
          Tap(onTap: _change, child: const T('Change', size: 15, w: 700, color: kSapphire)),
        ]),
      ),
      const SizedBox(height: 22),
      const T('One-time password', size: 13, w: 700, color: kInk2),
      const SizedBox(height: 8),
      SizedBox(
        height: 58,
        child: Stack(children: [
          Row(children: [
            for (var i = 0; i < _boxes; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: FadeIn(
                  delay: Duration(milliseconds: 100 + 45 * i),
                  dy: 12,
                  ms: 380,
                  child: _box(i, code),
                ),
              ),
            ],
          ]),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  scrollPadding: kFieldScrollPadding,
                  controller: _code,
                  focusNode: _codeFocus,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_boxes)],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() {});
                    if (v.length == _boxes && !motionOff) _verify();
                  },
                  style: const TextStyle(color: Colors.transparent, fontSize: 16),
                  decoration: const InputDecoration.collapsed(hintText: ''),
                ),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        const Sv('k64512c', size: 15, color: kBody),
        const SizedBox(width: 6),
        Expanded(
          child: _resendIn > 0
              ? Rt([const R('Resend code in '), R('0:${_resendIn.toString().padLeft(2, '0')}', w: 700, color: kInk)],
                  size: 13, color: kBody)
              : const T('Didn’t get it?', size: 13, color: kBody),
        ),
        Tap(onTap: _resend, child: T('Resend', size: 13, w: 700, color: _resendIn > 0 ? kSub : kSapphire)),
        if (_resendIn <= 0 && !ref.read(sampleModeProvider)) ...[
          const SizedBox(width: 14),
          Tap(onTap: () => _resend(via: DeliverVia.whatsapp), child: const T('Send on WhatsApp', size: 13, w: 700, color: kSapphire)),
        ],
      ]),
      const SizedBox(height: 22),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: _verifying
            ? const _Sending(key: ValueKey('v'), label: 'Verifying…')
            : PrimaryButton('Verify and continue', key: const ValueKey('c'), trailingArrow: true, onTap: _verify),
      ),
      if (MediaQuery.viewInsetsOf(context).bottom == 0) ...[
        const SizedBox(height: 30),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBorder)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Sv('k6f964a', size: 18, color: kInk2),
            SizedBox(width: 10),
            Expanded(child: T('SarvaMed will never call or message you asking for this code.', size: 13, lh: 1.45, color: kInk2)),
          ]),
        ),
      ],
    ]);
  }

  Widget _box(int i, String code) {
    final filled = i < code.length;
    final active = _codeFocus.hasFocus && i == code.length.clamp(0, _boxes - 1);
    return GestureDetector(
      onTap: () => _codeFocus.requestFocus(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 58,
        decoration: BoxDecoration(
          color: active ? Colors.white : kField,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? kSapphire : (filled ? kFaint : kBorderStrong), width: active ? 2 : 1),
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (c, a) => ScaleTransition(
                scale: Tween(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
                child: FadeTransition(opacity: a, child: c)),
            child: filled
                ? T(code[i], key: ValueKey('$i${code[i]}'), size: 22, w: 800)
                : (active ? const _Caret(key: ValueKey('c')) : const SizedBox(key: ValueKey('e'))),
          ),
        ),
      ),
    );
  }
}

class _Caret extends StatefulWidget {
  const _Caret({super.key});
  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  @override
  void initState() {
    super.initState();
    if (!motionOff) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _c, child: Container(width: 2, height: 24, color: kSapphire));
}

class _Sending extends StatelessWidget {
  const _Sending({super.key, this.label = 'Sending code…'});
  final String label;

  @override
  Widget build(BuildContext context) => LiquidGlass(
        height: 56,
        tint: kGlassSapphire,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const SizedBox(width: 18, height: 18, child: CupertinoActivityIndicator(color: Colors.white, radius: 8)),
          const SizedBox(width: 12),
          T(label, size: 16, w: 700, color: Colors.white),
        ]),
      );
}

/// After sign-in.
class AnimSuccessScreen extends ConsumerStatefulWidget {
  const AnimSuccessScreen({super.key, this.autoHome = false});

  /// Last step of sign-in: no button, it opens Home by itself after a moment.
  final bool autoHome;

  @override
  ConsumerState<AnimSuccessScreen> createState() => _AnimSuccessScreenState();
}

class _AnimSuccessScreenState extends ConsumerState<AnimSuccessScreen> {
  @override
  void initState() {
    super.initState();
    if (!motionOff) {
      HapticFeedback.heavyImpact();
      Future<void>.delayed(const Duration(milliseconds: 180), HapticFeedback.mediumImpact);
    }
    if (widget.autoHome && !motionOff) {
      _timer = Timer(const Duration(seconds: 5), _openHome);
    }
  }

  Timer? _timer;
  bool _left = false;

  /// Opens Home once, whether the 5 seconds ran out or the button was tapped.
  void _openHome() {
    if (_left || !mounted) return;
    _left = true;
    _timer?.cancel();
    finishOnboarding(context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return scene(canPop: false, children: [
      const SoftBackdrop(centerY: 0.3),
      Positioned(
          top: -120,
          right: -140,
          child: Container(width: 360, height: 360, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xCCE7EBF2)))),
      Positioned(
          bottom: 140,
          left: -160,
          child: Container(width: 320, height: 320, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFEDF1F6)))),
      Positioned.fill(
        child: Padding(
        padding: EdgeInsets.fromLTRB(28, widget.autoHome ? top : top + 72 - 47, 28, bottom > 0 ? bottom : 36),
        child: Column(children: [
          if (widget.autoHome) const Spacer(),
          const SizedBox(
            width: 330,
            height: 330,
            child: Stack(alignment: Alignment.center, children: [
              Confetti(width: 330, height: 350),
              MascotFrames(MascotFrames.happy, size: 300, pop: true),
            ]),
          ),
          FadeIn(
            delay: const Duration(milliseconds: 250),
            child: Column(children: [
              const SizedBox(height: 4),
              Pill(ref.read(authStateProvider).session?.hasMobile == false ? 'Signed in' : 'Number verified',
                  bg: kGreenTint, fg: kGreen, size: 13, h: 30, padX: 12, icon: const Sv('k7be1dd', size: 14, color: kGreen)),
              const SizedBox(height: 16),
              const T('You\'re all set', size: 34, w: 800, lh: 1.1, ls: -0.025, color: kSapphire, align: TextAlign.center),
              const SizedBox(height: 12),
              if (widget.autoHome)
                const BrandLogo(height: 40)
              else
                SizedBox(
                  width: 330,
                  child: Rt(const [R('Welcome to '), R('सर्व', w: 700), R('Med', w: 700), R('. Let\'s set up your profile.')],
                      size: 17, lh: 1.5, color: kInk2, align: TextAlign.center),
                ),
            ]),
          ),
          const Spacer(),
          if (widget.autoHome) ...[
            PrimaryButton('Go to Home', trailingArrow: true, onTap: _openHome),
            const SizedBox(height: 40),
          ] else ...[
            PrimaryButton('Set up your profile', trailingArrow: true, onTap: () => go(context, 'AccountDetails')),
            const SizedBox(height: 8),
            const SizedBox(height: 32, child: Center(child: T('Takes less than a minute', size: 13, color: kBody))),
          ],
        ]),
      )),
    ]);
  }
}

/// Reports its child's height after layout.
class _Measure extends SingleChildRenderObjectWidget {
  const _Measure({required this.onSize, required super.child});
  final ValueChanged<double> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _MeasureBox(onSize);

  @override
  void updateRenderObject(BuildContext context, _MeasureBox r) => r.onSize = onSize;
}

class _MeasureBox extends RenderProxyBox {
  _MeasureBox(this.onSize);
  ValueChanged<double> onSize;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != _last) {
      _last = h;
      WidgetsBinding.instance.addPostFrameCallback((_) => onSize(h));
    }
  }
}
