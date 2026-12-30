import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/api_exception.dart';
import '../core/providers.dart';
import '../features/auth/auth_controller.dart';
import '../native/kit/kit.dart';
import '../native/kit/scenes.dart' show SoftBackdrop;
import 'partner_config.dart';
import 'partner_providers.dart';

/// Sign-in with the store's or rider's registered mobile number and a
/// one-time code, in the customer app's sign-in look: the soft backdrop,
/// the app's name over it, and a frosted sheet that turns from the mobile
/// number into the code boxes in place. The server decides the role from
/// the number.
class PartnerSignIn extends ConsumerStatefulWidget {
  const PartnerSignIn({super.key});

  @override
  ConsumerState<PartnerSignIn> createState() => _PartnerSignInState();
}

class _PartnerSignInState extends ConsumerState<PartnerSignIn> {
  final _mobile = TextEditingController();
  final _code = TextEditingController();
  final _phoneFocus = FocusNode();
  final _codeFocus = FocusNode();
  bool _sent = false;
  bool _busy = false;
  String? _error;

  static const _boxes = 6;

  @override
  void initState() {
    super.initState();
    _phoneFocus.addListener(() => setState(() {}));
    _codeFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _mobile.dispose();
    _code.dispose();
    _phoneFocus.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() step) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
        ref.read(partnerSignInNoticeProvider.notifier).state = null;
        await ref.read(authRepositoryProvider).requestOtp(_mobile.text);
        if (!mounted) return;
        _code.clear();
        setState(() => _sent = true);
        WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
      });

  Future<void> _verify() => _run(() async {
        FocusManager.instance.primaryFocus?.unfocus();
        final session = await ref.read(authRepositoryProvider).verifyOtp(_mobile.text, _code.text.trim());
        await ref.read(authStateProvider).signIn(session);
      });

  void _change() {
    HapticFeedback.selectionClick();
    setState(() {
      _sent = false;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _phoneFocus.requestFocus());
  }

  String get _pretty {
    final m = _mobile.text;
    return m.length == 10 ? '+91 ${m.substring(0, 5)} ${m.substring(5)}' : '+91 $m';
  }

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(sampleModeProvider);
    final app = ref.watch(partnerAppKindProvider);
    final error = _error ?? ref.watch(partnerSignInNoticeProvider);
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final icon = switch (app) {
      PartnerAppKind.pharmacy => Icons.local_pharmacy_outlined,
      PartnerAppKind.rider => Icons.two_wheeler_rounded,
      PartnerAppKind.partner => Icons.handshake_outlined,
    };
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: kBg,
          body: Stack(children: [
            const SoftBackdrop(centerY: 0.28, lowGlowTop: 420),
            Positioned.fill(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(0, top + 28, 0, 0),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: SizedBox(
                          height: 44,
                          child: Row(children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              child: _sent
                                  ? BackSquare(key: const ValueKey('b'), onTap: _change)
                                  : const Sv('k575d5d', key: ValueKey('l'), w: 91.8, h: 30),
                            ),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Center(
                        child: Container(
                          width: 132,
                          height: 132,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const RadialGradient(center: Alignment(0, -0.4), colors: [Colors.white, kIce]),
                            border: Border.all(color: Colors.white),
                            boxShadow: [sh(0, 18, 40, kSapphire14)],
                          ),
                          child: Icon(icon, size: 56, color: kSapphire),
                        ),
                      ),
                      const SizedBox(height: 18),
                      T(app.title, size: 26, w: 800, ls: -0.02, align: TextAlign.center),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 36),
                        child: T(app.intro, size: 14, lh: 1.45, color: kSub, align: TextAlign.center),
                      ),
                      const SizedBox(height: 28),
                      _sheet(sample, error, bottom),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// The frosted sheet of the customer's sign-in: mobile number, then the code.
  Widget _sheet(bool sample, String? error, double bottom) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            padding: EdgeInsets.fromLTRB(24, 28, 24, bottom > 0 ? bottom + 8 : 30),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              gradient: const LinearGradient(begin: Alignment(-0.3, -1), end: Alignment(0.3, 1), colors: [kWhite92, kWhite78]),
              border: const Border(top: BorderSide(color: Colors.white), left: BorderSide(color: Colors.white), right: BorderSide(color: Colors.white)),
              boxShadow: [sh(0, -18, 40, kInk10)],
            ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (_sent) ..._codeStep() else ..._phoneStep(),
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: kRedTint, borderRadius: BorderRadius.circular(14)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.error_outline_rounded, size: 18, color: kRed),
                      const SizedBox(width: 8),
                      Expanded(child: T(error, size: 13, lh: 1.45, color: kRed, w: 600)),
                    ]),
                  ),
                ],
                if (sample) ...[
                  const SizedBox(height: 18),
                  const T('Sample data: any mobile number works, the code is 123456.', size: 13, color: kMuted, align: TextAlign.center),
                  const SizedBox(height: 12),
                  const _SampleRole(),
                ],
              ]),
            ),
          ),
        ),
      );

  List<Widget> _phoneStep() => [
        const Rt([R('Sign in with your '), R('registered mobile number', w: 700, color: kInk), R('. We\'ll send you a one-time password.')],
            size: 15, lh: 1.55, color: kBody),
        const SizedBox(height: 22),
        const T('Mobile number', size: 13, w: 700, color: kInk2),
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
                  controller: _mobile,
                  focusNode: _phoneFocus,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  onChanged: (v) {
                    setState(() {});
                    if (v.length == 10) HapticFeedback.selectionClick();
                  },
                  onSubmitted: (_) => _send(),
                  cursorColor: kSapphire,
                  style: ts(size: 17, w: 600, ls: 0.04),
                  decoration: InputDecoration.collapsed(hintText: '98765 43210', hintStyle: ts(size: 17, w: 600, ls: 0.04, color: kFaint)),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        PrimaryButton('Get OTP', trailingArrow: true, loading: _busy, onTap: _send),
      ];

  List<Widget> _codeStep() {
    final code = _code.text;
    return [
      const T('Enter the code', size: 28, w: 800, lh: 1.15, ls: -0.02),
      const SizedBox(height: 8),
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        Rt([const R('We sent a code to '), R(_pretty, w: 700, color: kInk), const R('. ')], size: 15, lh: 1.5, color: kBody),
        Tap(onTap: _change, child: const T('Change', size: 15, w: 700, color: kSapphire)),
      ]),
      const SizedBox(height: 22),
      const T('One-time password', size: 13, w: 700, color: kInk2),
      const SizedBox(height: 8),
      // The website (the counter PC's keyboard): one plain field.
      if (kIsWeb)
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: kField,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _codeFocus.hasFocus ? kSapphire : kBorderStrong, width: _codeFocus.hasFocus ? 1.5 : 1),
          ),
          alignment: Alignment.centerLeft,
          child: Material(
            type: MaterialType.transparency,
            child: TextField(
              controller: _code,
              focusNode: _codeFocus,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(_boxes)],
              onSubmitted: (_) => _verify(),
              cursorColor: kSapphire,
              style: ts(size: 20, w: 800, ls: 0.3),
              decoration: InputDecoration.collapsed(hintText: '123456', hintStyle: ts(size: 20, w: 800, ls: 0.3, color: kFaint)),
            ),
          ),
        )
      else
      SizedBox(
        height: 58,
        child: Stack(children: [
          Row(children: [
            for (var i = 0; i < _boxes; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _box(i, code)),
            ],
          ]),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              // still a field for screen readers (and the website's input)
              alwaysIncludeSemantics: true,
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
      const SizedBox(height: 22),
      PrimaryButton('Verify and continue', trailingArrow: true, loading: _busy, onTap: _verify),
      const SizedBox(height: 4),
      LinkButton('Change number', onTap: _change),
    ];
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
        child: Center(child: filled ? T(code[i], size: 22, w: 800) : const SizedBox()),
      ),
    );
  }
}

/// Sample data only: who the sample server signs you in as.
class _SampleRole extends ConsumerWidget {
  const _SampleRole();

  static const _roles = [('medical', 'Store'), ('partner', 'Rider'), ('admin', 'SarvaMed team')];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(sampleRoleProvider);
    return Column(children: [
      const T('Sign in as', size: 13, w: 700, color: kSub),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        for (final r in _roles)
          Choice(r.$2, selected: role == r.$1, onTap: () => ref.read(sampleRoleProvider.notifier).state = r.$1),
      ]),
    ]);
  }
}
