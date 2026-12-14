import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/api_exception.dart';
import '../../core/mobile_number.dart';
import '../../core/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/auth_repository.dart';
import '../kit/fields.dart';
import '../kit/kit.dart';
import '../nav.dart';

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// The step after sign-in: name, mobile number and email in one place. The
/// way the person signed in is already filled in, locked and marked
/// verified; the other one is optional here. A new mobile number is confirmed
/// with a code before it is saved (`POST /me/mobile`), and orders ask for one.
class AccountDetailsScreen extends ConsumerStatefulWidget {
  const AccountDetailsScreen({super.key});

  @override
  ConsumerState<AccountDetailsScreen> createState() => _AccountDetailsScreenState();
}

class _AccountDetailsScreenState extends ConsumerState<AccountDetailsScreen> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _email = TextEditingController();
  late final AuthSession _s;

  /// Signed in with Google or Apple: that email is theirs and already verified.
  late final bool _emailVerified;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _s = ref.read(authStateProvider).session ?? const AuthSession(mobile: '', accessToken: '');
    final method = ref.read(keyValueStoreProvider).getString('last_login_method');
    _emailVerified = (method == 'google' || method == 'apple') && (_s.email ?? '').isNotEmpty;
    _name.text = _s.name ?? '';
    _email.text = _s.email ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    super.dispose();
  }

  Widget _locked(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(left: 2, bottom: 6), child: T(label, size: 13, w: 700, color: kSub)),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorder)),
          child: Row(children: [
            Expanded(child: T(value, size: 15, w: 600, maxLines: 1)),
            const Icon(Icons.check_circle, size: 18, color: kGreen),
            const SizedBox(width: 6),
            const T('Verified', size: 13, w: 700, color: kGreen),
          ]),
        ),
      ]);

  String get _prettyMobile => '+91 ${_s.mobile.substring(0, 5)} ${_s.mobile.substring(5)}';

  /// Sends a code to the new number and asks for it. True when it is saved.
  Future<bool> _confirmMobile(String mobile) async {
    final sent = await ref.read(authRepositoryProvider).requestOtp(mobile);
    if (!mounted) return false;
    final code = TextEditingController();
    final done = await showFormSheet<bool>(
      context,
      title: 'Confirm your number',
      action: 'Confirm',
      body: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const T('We sent a code to your new number.', size: 14, color: kSub, lh: 1.5),
        const SizedBox(height: 14),
        NField(
            label: 'Code',
            controller: code,
            hint: '123456',
            autofocus: true,
            keyboard: TextInputType.number,
            autofill: const [AutofillHints.oneTimeCode],
            formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)]),
      ]),
      onDone: () => code.text.length >= (sent.length ?? 4) ? true : null,
    );
    if (done != true) return false;
    await ref.read(apiClientProvider).send('POST', '/me/mobile', body: {'requestId': sent.requestId, 'otp': code.text});
    return true;
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      toast(context, 'Enter your name');
      return;
    }
    String? mobile;
    if (!_s.hasMobile && _mobile.text.isNotEmpty) {
      mobile = MobileNumber.normalize(_mobile.text);
      if (mobile == null) {
        toast(context, 'Enter a valid 10-digit mobile number');
        return;
      }
    }
    final email = _email.text.trim();
    if (!_emailVerified && email.isNotEmpty && !_emailRe.hasMatch(email)) {
      toast(context, 'Enter a valid email address');
      return;
    }
    setState(() => _saving = true);
    try {
      final sample = ref.read(sampleModeProvider);
      var savedMobile = false;
      if (!sample) {
        final api = ref.read(apiClientProvider);
        final body = <String, Object?>{
          if (name != (_s.name ?? '')) 'personalDetails': {'name': name},
          if (!_emailVerified && email != (_s.email ?? '')) 'email': email,
        };
        if (body.isNotEmpty) await api.send('PATCH', '/me', body: body);
        if (mobile != null) savedMobile = await _confirmMobile(mobile);
      } else {
        savedMobile = mobile != null;
      }
      await ref.read(authStateProvider).updateProfile(name: name, email: email.isEmpty ? null : email, mobile: savedMobile ? mobile : null);
      if (!mounted) return;
      go(context, 'Profile');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) => NScreen(
        headerHeight: 84,
        header: const TopBar(title: 'Your details', titleSize: 19, back: false),
        bottom: BottomBar(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          PrimaryButton(_saving ? 'Saving…' : 'Continue', trailingArrow: true, onTap: _save),
          SizedBox(height: 44, child: Center(child: LinkButton('Skip for now', onTap: () => context.go('/home')))),
        ])),
        slivers: [
          box(
            VStack(gap: 16, [
              const T('Tell us a little about you so the pharmacist and delivery person can reach you.', size: 15, lh: 1.5, color: kSub),
              NField(label: 'Name', controller: _name, hint: 'Your full name', autofill: const [AutofillHints.name]),
              if (_s.hasMobile)
                _locked('Mobile number', _prettyMobile)
              else ...[
                NField(
                    label: 'Mobile number (optional)',
                    controller: _mobile,
                    hint: '98765 43210',
                    prefix: '+91',
                    keyboard: TextInputType.phone,
                    autofill: const [AutofillHints.telephoneNumberNational],
                    formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)]),
                const T('We\'ll send a code to confirm it. You\'ll need one before your first order.', size: 13, lh: 1.45, color: kSub),
              ],
              if (_emailVerified)
                _locked('Email', _s.email!)
              else
                NField(label: 'Email (optional)', controller: _email, hint: 'name@company.com', keyboard: TextInputType.emailAddress, autofill: const [AutofillHints.email]),
            ]),
            t: 8,
          ),
        ],
      );
}
