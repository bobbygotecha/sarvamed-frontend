import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/order.dart';
import '../kit/kit.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  final List<(String, Color, Color, String, String)> _upi = [
    ('GPay', kPayBlueTint, kPayBlue, 'Google Pay', 'ananya@okhdfcbank'),
    ('Pe', const Color(0xFFF1E9FB), kPhonePe, 'PhonePe', '98765 43210@ybl'),
  ];
  String _default = 'Google Pay';
  bool _card = true;

  Future<void> _remove(String name, VoidCallback apply) async {
    final ok = await confirm(context, 'Remove $name?', 'You can add it again any time.', ok: 'Remove', destructive: true);
    if (!ok || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(apply);
  }

  /// On the live server nothing is saved here: you pay at checkout with any
  /// UPI app, card or net banking on the gateway's page, or in cash.
  Widget _live() {
    final cod = (ref.watch(appFeaturesProvider).valueOrNull ?? const <String, dynamic>{})['cashOnDelivery'] != false;
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'Payment methods', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 18, [
            NGroup(inset: 0, [
              NRow(
                leading: IconTile('k931f87'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                title: 'UPI',
                sub: 'Google Pay, PhonePe, Paytm or any UPI app',
              ),
              NRow(
                leading: IconTile('kd26d86'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                title: 'Cards and net banking',
                sub: 'Entered on the bank’s secure page, never stored by SarvaMed',
              ),
              if (cod)
                NRow(
                  leading: IconTile('kb2ac91'),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  title: 'Cash on delivery',
                  sub: 'Pay the delivery partner at your door',
                ),
            ]),
            const T('You choose how to pay each time you place an order.', size: 13, lh: 1.45, color: kSub),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(sampleModeProvider)) return _live();
    Widget x(VoidCallback onTap, String label) => Semantics(
          label: tr(label),
          button: true,
          child: Tap(
            scale: 0.88,
            onTap: onTap,
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: kBg),
              child: const Center(child: Sv('k983d2c', size: 16, color: kSub)),
            ),
          ),
        );
    Widget mark(String t, Color bg, Color fg) => Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Center(child: T(t, size: 12, w: 800, ls: -0.02, color: fg)),
        );
    Widget section(String title, Widget child) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 0, 8), child: T(title, size: 12, w: 800, ls: 0.12, color: kSub)),
          child,
        ]);
    return NScreen(
      headerHeight: 80,
      header: const TopBar(title: 'Payment methods', titleSize: 19),
      slivers: [
        box(
          VStack(gap: 18, [
            FadeIn(
              child: Container(
                height: 196,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment(-0.5, -1), end: Alignment(0.5, 1), colors: [kSapphire, kNavy]),
                  boxShadow: [sh(0, 20, 40, kInk25)],
                ),
                child: Stack(children: [
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: RadialGradient(center: Alignment(1, -1), radius: 1.1, colors: [kAzure, kAzure00], stops: [0, 0.7])),
                    ),
                  ),
                  Positioned(
                    right: -40,
                    bottom: -60,
                    child: Container(
                        width: 200, height: 200, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kTeal25))),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: TextCap(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Row(children: [
                        T('HDFC BANK', size: 13, w: 700, ls: 0.08, color: kOnDark),
                        Spacer(),
                        Text('VISA',
                            style: TextStyle(
                                fontFamily: kFont,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                fontStyle: FontStyle.italic,
                                color: Colors.white)),
                      ]),
                      const SizedBox(height: 22),
                      Container(
                        width: 40,
                        height: 30,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: const LinearGradient(
                              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE9D8A6), kTeal]),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const T('•••• •••• •••• 4821', size: 19, w: 700, ls: 0.14, color: Colors.white),
                      const SizedBox(height: 10),
                      const Row(children: [
                        T('ANANYA SHARMA', size: 13, color: kOnDark),
                        Spacer(),
                        T('08/29', size: 13, color: kOnDark),
                      ]),
                    ])),
                  ),
                ]),
              ),
            ),
            section(
              'UPI',
              NGroup(inset: 0, [
                for (final u in _upi)
                  NRow(
                    leading: mark(u.$1, u.$2, u.$3),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    title: u.$4,
                    sub: u.$5,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_default == u.$4) const Pill('Default', h: 24, padX: 9, w: 800),
                      const SizedBox(width: 8),
                      x(
                          () => _remove(u.$4, () {
                                _upi.remove(u);
                                if (_default == u.$4 && _upi.isNotEmpty) _default = _upi.first.$4;
                              }),
                          'Remove ${u.$4}'),
                    ]),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _default = u.$4);
                      toast(context, '${u.$4} is now your default');
                    },
                  ),
              ]),
            ),
            section(
              'CARDS',
              NGroup(inset: 0, [
                if (_card)
                  NRow(
                    leading: IconTile('kd26d86'),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    title: 'HDFC Bank Visa ••4821',
                    sub: 'Expires 08/29',
                    trailing: x(() => _remove('this card', () => _card = false), 'Remove card'),
                  ),
                NRow(
                  leading: IconTile('k4b6b28'),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  title: 'Add a credit or debit card',
                  onTap: () => toast(context, 'Card details are entered on the bank’s secure page'),
                ),
              ]),
            ),
            NGroup(inset: 0, [
              NRow(
                leading: IconTile('kb2ac91'),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                title: 'Cash on delivery',
                sub: 'Available on orders up to ₹5,000',
              ),
            ]),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}
