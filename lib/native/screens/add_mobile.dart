import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/api_exception.dart';
import '../../core/providers.dart';
import '../data/family.dart';
import '../kit/kit.dart';

/// Adds a mobile number to an account that has none (people who signed in
/// with Google or Apple): a code is sent to the number (`POST /auth/otp/send`)
/// and checked by `POST /me/mobile`. Returns true once the number is saved.
Future<bool> addMobile(BuildContext context) async {
  final ok = await showAppSheet<bool>(
    context,
    title: 'Add your mobile number',
    subtitle: 'Pharmacists and delivery partners call this number about your orders.',
    builder: (c, sc) => _AddMobile(controller: sc),
  );
  return ok == true;
}

/// Saves the email on your account (`PATCH /me`).
Future<void> updateEmail(WidgetRef ref, String email) async {
  await ref.read(apiClientProvider).send('PATCH', '/me', body: {'email': email.trim()});
  ref.invalidate(meProvider);
}

/// A plain check that an email looks like one.
bool looksLikeEmail(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());

class _AddMobile extends ConsumerStatefulWidget {
  const _AddMobile({required this.controller});
  final ScrollController controller;

  @override
  ConsumerState<_AddMobile> createState() => _AddMobileState();
}

class _AddMobileState extends ConsumerState<_AddMobile> {
  final _number = TextEditingController();
  final _code = TextEditingController();
  String? _requestId;
  int _length = 6;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref.read(apiClientProvider).send('POST', '/auth/otp/send', body: {'mobile': '+91${_number.text}'});
      final m = r is Map ? r : const {};
      if (!mounted) return;
      setState(() {
        _requestId = '${m['requestId'] ?? ''}';
        final len = m['otpLength'];
        if (len is int && len >= 4 && len <= 8) _length = len;
        _busy = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).send('POST', '/me/mobile', body: {'requestId': _requestId, 'otp': _code.text});
      await ref.read(keyValueStoreProvider).setString('mobile_verified', '1');
      ref.invalidate(meProvider);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      toast(context, 'Mobile number verified');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      }
    }
  }

  Widget _box(Widget child) => Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: kField, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBorderStrong)),
        child: child,
      );

  Widget _field(TextEditingController c, {required int max, String hint = '', double ls = 0, List<String>? autofill}) => Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: max,
          autofillHints: autofill,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => setState(() => _error = null),
          cursorColor: kSapphire,
          style: ts(size: 18, w: 700, ls: ls),
          decoration: InputDecoration.collapsed(hintText: tr(hint), hintStyle: ts(size: 17, w: 500, color: kSub)).copyWith(counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final sent = _requestId != null;
    return SheetList(
      controller: widget.controller,
      padding: sheetPad(context, top: 8),
      children: [
        if (!sent) ...[
          _box(Row(children: [
            const T('+91', size: 18, w: 700, color: kInk2),
            const SizedBox(width: 12),
            Expanded(child: _field(_number, max: 10, hint: '10-digit mobile number', ls: 0.04, autofill: const [AutofillHints.telephoneNumberNational])),
          ])),
        ] else ...[
          Row(children: [
            const T('Code sent to', size: 14, w: 600, color: kBody),
            const SizedBox(width: 4),
            Expanded(child: T('+91 ${_number.text}', size: 14, w: 700, color: kInk2)), // i18n: keep
            LinkButton('Change', onTap: () => setState(() {
                  _requestId = null;
                  _code.clear();
                  _error = null;
                })),
          ]),
          const SizedBox(height: 10),
          _box(Center(child: _field(_code, max: _length, hint: _length == 6 ? '6-digit code' : '4-digit code', ls: 0.3, autofill: const [AutofillHints.oneTimeCode]))),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          T(_error!, size: 13, w: 600, color: kRed),
        ],
        const SizedBox(height: 18),
        if (!sent)
          PrimaryButton('Send code', enabled: _number.text.length == 10, loading: _busy, onTap: _send)
        else
          PrimaryButton('Verify', enabled: _code.text.length == _length, loading: _busy, onTap: _verify),
        if (sent) SizedBox(height: 44, child: Center(child: LinkButton('Send a new code', onTap: _busy ? () {} : _send))),
      ],
    );
  }
}
