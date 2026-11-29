import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/sm_button.dart';
import '../../core/widgets/sm_text_field.dart';
import 'auth_controller.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.mobile});

  /// 10 digits.
  final String mobile;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _resendSeconds = 30;

  final _controller = TextEditingController();
  Timer? _timer;
  int _left = _resendSeconds;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _left = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
      }
      if (mounted) setState(() => _left = _left > 0 ? _left - 1 : 0);
    });
  }

  Future<void> _verify() async {
    if (_loading) return;
    final code = _controller.text;
    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session =
          await ref.read(authRepositoryProvider).verifyOtp(widget.mobile, code);
      if (!mounted) return;
      ref.read(authStateProvider).signIn(session);
      context.go('/home');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(authRepositoryProvider).requestOtp(widget.mobile);
      if (!mounted) return;
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: SmColors.textPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              SmSpace.screenMargin, SmSpace.s8, SmSpace.screenMargin, SmSpace.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Enter the code', style: SmText.h1.copyWith(color: SmColors.textPrimary)),
              const SizedBox(height: SmSpace.s8),
              Text(
                'We sent a 6-digit code to ${MobileNumber.pretty(widget.mobile)}.',
                style: SmText.body.copyWith(color: SmColors.textSecondary),
              ),
              const SizedBox(height: SmSpace.s24),
              SmTextField(
                key: const Key('otpField'),
                label: '6-digit code',
                hint: '••••••',
                controller: _controller,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                maxLength: 6,
                autofocus: true,
                errorText: _error,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (v) {
                  if (_error != null) setState(() => _error = null);
                  if (v.length == 6) _verify();
                },
                onSubmitted: (_) => _verify(),
                autofillHints: const [AutofillHints.oneTimeCode],
              ),
              const SizedBox(height: SmSpace.s24),
              SmButton(label: 'Verify and continue', loading: _loading, onPressed: _verify),
              const SizedBox(height: SmSpace.s16),
              Center(
                child: _left > 0
                    ? Text('Send a new code in ${_left}s',
                        style: SmText.small.copyWith(color: SmColors.textSecondary))
                    : SmButton(
                        label: 'Send a new code',
                        kind: SmButtonKind.ghost,
                        expand: false,
                        onPressed: _resend,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
