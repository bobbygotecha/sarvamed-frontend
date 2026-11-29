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
import '../../core/widgets/swara.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final mobile = MobileNumber.normalize(_controller.text);
    if (mobile == null) {
      setState(() => _error = friendlyError(const ApiException('invalid_mobile')));
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).requestOtp(mobile);
      if (!mounted) return;
      setState(() => _loading = false);
      await context.push<void>('/otp', extra: mobile);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              SmSpace.screenMargin, SmSpace.s32, SmSpace.screenMargin, SmSpace.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: Swara(size: 140)),
              const SizedBox(height: SmSpace.s24),
              Text('Welcome to SarvaMed', style: SmText.h1.copyWith(color: SmColors.textPrimary)),
              const SizedBox(height: SmSpace.s8),
              Text(
                'Enter your mobile number. We will send you a 6-digit code.',
                style: SmText.body.copyWith(color: SmColors.textSecondary),
              ),
              const SizedBox(height: SmSpace.s24),
              SmTextField(
                key: const Key('mobileField'),
                label: 'Mobile number',
                hint: '98765 43210',
                controller: _controller,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofocus: false,
                errorText: _error,
                prefix: Text('+91', style: SmText.bodyStrong),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
                autofillHints: const [AutofillHints.telephoneNumberNational],
              ),
              const SizedBox(height: SmSpace.s24),
              SmButton(label: 'Send code', loading: _loading, onPressed: _submit),
              const SizedBox(height: SmSpace.s16),
              Text(
                'By continuing you agree to our Terms and Privacy Policy.',
                style: SmText.small.copyWith(color: SmColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
