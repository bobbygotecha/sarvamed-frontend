import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/format.dart';
import '../data/wallet.dart';
import '../kit/kit.dart';
import '../nav.dart';

class WalletAddScreen extends ConsumerStatefulWidget {
  const WalletAddScreen({super.key});

  @override
  ConsumerState<WalletAddScreen> createState() => _WalletAddScreenState();
}

class _WalletAddScreenState extends ConsumerState<WalletAddScreen> {
  final _ctrl = TextEditingController(text: '500');
  final _focus = FocusNode();
  int _method = 0;
  bool _busy = false;

  static const _methods = [
    ('GPay', Color(0xFFE8F0FE), Color(0xFF1A56C4), 'Google Pay', 'ananya@okhdfc', true),
    ('Pe', Color(0xFFF1E8FB), Color(0xFF5F259F), 'PhonePe', 'UPI app on this phone', false),
    ('HDFC', kBlueTint, kSapphire, 'HDFC Bank card', 'Visa •••• 4821', false),
    ('NB', kBlueTint, kSapphire, 'Net banking', 'All major banks', false),
  ];

  int get _amount => int.tryParse(_ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _add(int v) {
    HapticFeedback.selectionClick();
    final n = (_amount + v).clamp(0, 10000);
    setState(() => _ctrl.text = '$n');
  }

  Future<void> _pay() async {
    final amt = _amount;
    if (amt < 50 || amt > 10000) {
      HapticFeedback.heavyImpact();
      toast(context, amt < 50 ? 'Add at least ₹50' : 'You can add up to ₹10,000 at a time');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      await ref.read(apiClientProvider).send('POST', '/wallet/topup', body: {'amount': '$amt', 'method': _methods[_method].$1});
    } catch (_) {}
    ref.invalidate(walletProvider);
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    toast(context, '${rupees(amt)} added to your wallet');
    back(context);
  }

  @override
  Widget build(BuildContext context) {
    final w = ref.watch(walletProvider).valueOrNull ?? WalletView.sample;
    final amt = _amount;
    final toBonus = (1000 - amt).clamp(0, 1000);
    const card = cardShadow;
    final m = _methods[_method];
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: NScreen(
        headerHeight: 88,
        header: TopBar(title: 'Add money', titleSize: 20, sub: 'Wallet balance ${rupees(w.balance)}'),
        bottom: BottomBar(
          padding: const EdgeInsets.fromLTRB(20, 34, 20, 0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Row(children: [
                const T('New balance', size: 13, color: kSub),
                const Spacer(),
                T(rupees(w.balance + amt), size: 15, w: 700),
              ]),
            ),
            _busy
                ? const PrimaryButton('Adding…', enabled: false)
                : PrimaryButton(
                    'Add ${rupees(amt)} with ${m.$1 == 'HDFC' ? 'card' : m.$1 == 'NB' ? 'net banking' : m.$1}',
                    icon: const Sv('kbf01c0', size: 17, color: Colors.white),
                    onTap: _pay),
            const SizedBox(height: 10),
            const T('Secured by UPI · Your bank details are never stored', size: 12, color: kSub, align: TextAlign.center),
          ]),
        ),
        slivers: [
          box(
            VStack(gap: 18, [
              Card2(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                shadow: card,
                child: Column(children: [
                  const T('Enter amount', size: 13, w: 700, color: kSub),
                  const SizedBox(height: 6),
                  Container(
                    height: 76,
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kBorder, width: 2))),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const T('₹', size: 34, w: 800, color: kMuted),
                      const SizedBox(width: 4),
                      IntrinsicWidth(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 60, maxWidth: 240),
                          child: Material(
                            type: MaterialType.transparency,
                            child: TextField(
                              controller: _ctrl,
                              focusNode: _focus,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
                              textAlign: TextAlign.center,
                              cursorColor: kSapphire,
                              onChanged: (_) => setState(() {}),
                              style: ts(size: 50, w: 800, ls: -0.04),
                              decoration: InputDecoration.collapsed(hintText: '0', hintStyle: ts(size: 50, w: 800, color: kDash)),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  const T('Min ₹50 · Max ₹10,000 at a time', size: 12, w: 700, color: kMuted),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (final v in const [100, 500, 1000, 2000]) ...[
                      if (v != 100) const SizedBox(width: 6),
                      Expanded(
                        child: Tap(
                          scale: 0.94,
                          haptic: false,
                          onTap: () => _add(v),
                          child: Container(
                            height: 40,
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: kChipLine, width: 1.5)),
                            child: Center(child: T('+ ${rupees(v)}', size: 13, w: 800, color: kSapphire)),
                          ),
                        ),
                      ),
                    ],
                  ]),
                ]),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kTealTint, kPaper]),
                  border: Border.all(color: kTealLine),
                ),
                child: Column(children: [
                  Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: softShadow),
                      child: const Center(child: Sv('kb2f850', size: 19, color: kSapphire)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const T('Add ₹1,000, get ₹50 bonus', size: 15, w: 800),
                        T(toBonus == 0 ? 'Bonus unlocked. ₹50 comes with this top-up' : 'Just ${rupees(toBonus)} more to unlock it',
                            size: 13, color: kBody),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      height: 8,
                      color: const Color(0x1410243E),
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOutCubic,
                        widthFactor: (amt / 1000).clamp(0.0, 1.0),
                        child: Container(
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                gradient: const LinearGradient(colors: [Color(0xFF8FB1AF), kSapphire]))),
                      ),
                    ),
                  ),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 10), child: Label('PAY USING')),
                VStack(gap: 10, [for (var i = 0; i < _methods.length; i++) _methodRow(i)]),
              ]),
            ]),
            t: 4,
            b: 20,
          ),
        ],
      ),
    );
  }

  Widget _methodRow(int i) {
    final m = _methods[i];
    final on = _method == i;
    return Tap(
      scale: 0.98,
      onTap: () => setState(() => _method = i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? kSapphire : kBorderSoft, width: 1.5),
          boxShadow: on ? selectedShadow : const [],
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: m.$2, borderRadius: BorderRadius.circular(12)),
            child: Center(child: T(m.$1, size: 12, w: 800, ls: -0.02, color: m.$3)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                T(m.$4, size: 15, w: 700),
                if (m.$6) ...[
                  const SizedBox(width: 8),
                  const Pill('Fastest', bg: kGreenTint, fg: kGreen, size: 11, w: 800, h: 20, padX: 8),
                ],
              ]),
              const SizedBox(height: 2),
              T(m.$5, size: 13, lh: 1.4, color: kSub),
            ]),
          ),
          NRadio(value: on),
        ]),
      ),
    );
  }
}
