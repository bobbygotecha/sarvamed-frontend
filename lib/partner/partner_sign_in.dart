import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/api_exception.dart';
import '../core/providers.dart';
import '../features/auth/auth_controller.dart';
import '../native/kit/fields.dart';
import '../native/kit/kit.dart';
import 'partner_config.dart';
import 'partner_providers.dart';

/// Sign-in with the store's or rider's registered mobile number and a
/// one-time code. The server decides the role from the number.
class PartnerSignIn extends ConsumerStatefulWidget {
  const PartnerSignIn({super.key});

  @override
  ConsumerState<PartnerSignIn> createState() => _PartnerSignInState();
}

class _PartnerSignInState extends ConsumerState<PartnerSignIn> {
  final _mobile = TextEditingController();
  final _code = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _mobile.dispose();
    _code.dispose();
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
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
        ref.read(partnerSignInNoticeProvider.notifier).state = null;
        await ref.read(authRepositoryProvider).requestOtp(_mobile.text);
        if (mounted) setState(() => _sent = true);
      });

  Future<void> _verify() => _run(() async {
        final session = await ref.read(authRepositoryProvider).verifyOtp(_mobile.text, _code.text.trim());
        await ref.read(authStateProvider).signIn(session);
      });

  @override
  Widget build(BuildContext context) {
    final sample = ref.watch(sampleModeProvider);
    final app = ref.watch(partnerAppKindProvider);
    final error = _error ?? ref.watch(partnerSignInNoticeProvider);
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 48, 24, 24), children: [
          T(app.title, size: 28, w: 800),
          const SizedBox(height: 6),
          T(app.intro, size: 15, lh: 1.45, color: kSub),
          const SizedBox(height: 28),
          NField(
            label: 'Mobile number',
            controller: _mobile,
            prefix: '+91',
            keyboard: TextInputType.phone,
            formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
          ),
          if (_sent) ...[
            const SizedBox(height: 16),
            NField(
              label: 'Code',
              controller: _code,
              keyboard: TextInputType.number,
              autofocus: true,
              formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            T(error, size: 14, color: kRed, lh: 1.4),
          ],
          const SizedBox(height: 24),
          PrimaryButton(_sent ? 'Sign in' : 'Send code', loading: _busy, onTap: _sent ? _verify : _send),
          if (_sent) LinkButton('Change number', onTap: () => setState(() => _sent = false)),
          if (sample) ...[
            const SizedBox(height: 12),
            const T('Sample data: any mobile number works, the code is 123456.', size: 13, color: kMuted, align: TextAlign.center),
            const SizedBox(height: 12),
            const _SampleRole(),
          ],
        ]),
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
      const SizedBox(height: 6),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        for (final r in _roles)
          ChoiceChip(
            label: Text(tr(r.$2)),
            selected: role == r.$1,
            onSelected: (_) => ref.read(sampleRoleProvider.notifier).state = r.$1,
          ),
      ]),
    ]);
  }
}
