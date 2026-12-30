import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/doses.dart';
import '../data/family.dart';
import '../data/interactions.dart';
import '../data/rx_read.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../kit/safety.dart';
import '../nav.dart';
import 'cart_live.dart';

class _Line {
  _Line(this.id, this.name, this.pack, this.price, this.qty, this.days, this.generic);
  final int id;
  final String name;
  final String pack;
  final int price;
  int qty;
  final String days;
  final int generic;
}

class RxCartScreen extends ConsumerStatefulWidget {
  const RxCartScreen({super.key});

  @override
  ConsumerState<RxCartScreen> createState() => _RxCartScreenState();
}

class _RxCartScreenState extends ConsumerState<RxCartScreen> {
  // With sample data only (the live app shows the real cart): the medicines
  // read from the prescription just uploaded, else the design's sample.
  late final RxRead? _read = _readNow();
  late final List<_Line> _lines = _linesFor(_read);

  RxRead? _readNow() {
    final r = ref.read(rxScanProvider).read;
    return r != null && r.done && r.matched.isNotEmpty ? r : null;
  }

  static int _qty(int? q) => q == null || q < 1 ? 1 : (q > 9 ? 9 : q);

  static List<_Line> _linesFor(RxRead? r) {
    if (r == null) {
      return [
        _Line(1, 'Telmisartan 40 mg', 'Strip of 15 tablets · 1 tab in the morning', 142, 2, '30 days', 64),
        _Line(2, 'Metformin 500 mg', 'Strip of 20 tablets · 1 tab twice a day', 38, 3, '30 days', 22),
        _Line(3, 'Atorvastatin 10 mg', 'Strip of 15 tablets · 1 tab at night', 96, 2, '30 days', 42),
      ];
    }
    return [
      for (final m in r.matched)
        if (m.match case final x?)
          _Line(x.medicineId, [x.name, if (x.strength.isNotEmpty && !x.name.contains(x.strength)) x.strength].join(' '), m.how,
              (x.price ?? 0).round(), _qty(m.quantity), m.duration, (x.price ?? 0).round()),
    ];
  }
  bool _generics = false;
  String _pay = payMethod;
  bool _busy = false;

  int get _items => _lines.fold(0, (s, l) => s + l.price * l.qty);
  int get _savings => _generics ? _lines.fold(0, (s, l) => s + (l.price - l.generic) * l.qty) : 0;
  int get _total => _items - _savings;
  int get _genericSave => _lines.fold(0, (s, l) => s + (l.price - l.generic) * l.qty);

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(sampleModeProvider)) return const CartLive();
    final pad = MediaQuery.paddingOf(context).bottom;
    // What's in the cart, checked against what the patient already takes.
    final family = ref.watch(familyProvider).valueOrNull ?? const <Member>[];
    final patient = family.where((m) => m.relation == 'father').firstOrNull;
    final taking = ref.watch(dosesProvider).valueOrNull ?? const <Dose>[];
    final clash = checkInteractions([
      for (final l in _lines) (name: l.name, at: null),
      for (final d in taking)
        if (d.memberId == patient?.id) (name: d.name, at: null),
    ]);
    return NScreen(
      headerHeight: 84,
      header: TopBar(
          title: 'Your cart',
          sub: switch (_read) {
            null => 'For Papa · from Dr. Meera Rao',
            RxRead r when r.doctorName.isEmpty => 'From your prescription',
            RxRead r => 'From ${r.doctorName}',
          },
          titleSize: 19),
      bottom: Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, pad > 0 ? pad : 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          boxShadow: [sh(0, -10, 30, kInk08)],
        ),
        child: Row(children: [
          Tap(
            scale: 0.95,
            onTap: _pickPayment,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Flexible(child: T('PAY USING', size: 12, w: 700, color: kSub, ellipsis: true)),
                  SizedBox(width: 4),
                  Sv('k8359ad', size: 13, color: kSub),
                ]),
                T(_pay, size: 15, w: 800, ellipsis: true),
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Tap(
              onTap: _busy ? null : _place,
              child: LiquidGlass(
                height: 56,
                radius: 999,
                tint: kGlassSapphire,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                // A fixed-height pill: its words stay at most 130% of their size.
                child: TextCap(
                  max: 1.3,
                  child: Row(children: [
                  Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: T('₹$_total', key: ValueKey(_total), size: 16, w: 700, color: Colors.white, lh: 1.15),
                    ),
                    const T('TOTAL', size: 12, w: 600, color: kOnDark, lh: 1.15),
                  ]),
                  const Spacer(),
                  if (_busy)
                    const CupertinoActivityIndicator(color: Colors.white)
                  else ...[
                    const Flexible(child: T('Place order', size: 16, w: 700, color: Colors.white, ellipsis: true)),
                    const SizedBox(width: 6),
                    const Sv('k296775', size: 18, color: Colors.white),
                  ],
                ]),
                ),
              ),
            ),
          ),
        ]),
      ),
      slivers: [
        box(
          VStack(gap: 18, [
            if (clash.isNotEmpty) InteractionCard(clash, who: 'this order'),
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'RxViewer'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment(-0.6, -1),
                    end: Alignment(0.6, 1),
                    colors: [kAzure, kSapphire, kNavy],
                    stops: [0, 0.6, 1],
                  ),
                ),
                child: HStack(gap: 12, [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: kCareTeal, border: Border.all(color: kWhite25)),
                    child: const Center(child: Sv('kcc9154', size: 21, color: Colors.white)),
                  ),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Verified by a pharmacist', size: 15, w: 800, color: Colors.white),
                      T('Priya N., B.Pharm · today, 4:16 PM', size: 13, color: kOnDark),
                    ]),
                  ),
                  const T('View Rx', size: 13, w: 700, color: Colors.white),
                  const Sv('k296775', size: 15, color: Colors.white),
                ]),
              ),
            ),
            Card2(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(children: [
                    Expanded(child: T('${_lines.length} medicines, as prescribed', size: 16, w: 800)),
                    LinkButton('Edit', size: 14, onTap: () => openMedicineSearch(context)),
                  ]),
                ),
                for (var i = 0; i < _lines.length; i++) _line(_lines[i], first: i == 0),
                for (final m in _read?.unmatched ?? const <RxMed>[])
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
                    child: Row(children: [
                      Expanded(child: T(m.label, size: 15, w: 700, color: kMuted, maxLines: 1, ellipsis: true)),
                      const T('Pharmacy will find this', size: 12, color: kSub),
                    ]),
                  ),
              ]),
            ),
            Tap(
              scale: 0.98,
              onTap: () => openMedicineSearch(context),
              child: const Dashed(
                radius: 16,
                child: SizedBox(
                  height: 48,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Sv('kb52136', size: 17, color: kSapphire),
                    SizedBox(width: 8),
                    T('Add more medicines', size: 14, w: 700, color: kSapphire),
                  ]),
                ),
              ),
            ),
            Card2(
              padding: EdgeInsets.zero,
              child: NRow(
                leading: IconTile('k7cd3c5', tone: Tone.green),
                title: 'Switch to trusted generics',
                sub: _generics ? 'On · saving ₹$_genericSave' : 'Same salt, save ₹$_genericSave',
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                trailing: NSwitch(value: _generics, onChanged: (v) => setState(() => _generics = v)),
                onTap: () => setState(() => _generics = !_generics),
              ),
            ),
            Card2(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('Bill details', size: 16, w: 800),
                const SizedBox(height: 12),
                _bill('Item total', '₹$_items'),
                _bill('Generic savings', _savings == 0 ? '₹0' : '−₹$_savings', green: true),
                _bill('Delivery', 'FREE', green: true),
                Container(height: 1, color: kLine, margin: const EdgeInsets.symmetric(vertical: 6)),
                Row(children: [
                  const Expanded(child: T('To pay', size: 16, w: 800)),
                  T('₹$_total', size: 16, w: 800),
                ]),
              ]),
            ),
            Card2(
              padding: EdgeInsets.zero,
              child: NRow(
                icon: 'k9b9078',
                title: 'Arriving today by 7:30 PM',
                sub: 'Home · Flat 302, 5th Block, Koramangala',
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                trailing: const T('Change', size: 14, w: 700, color: kSapphire),
                onTap: () => go(context, 'Addresses'),
              ),
            ),
            const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Sv('k90b2ac', size: 17, color: kSub),
              SizedBox(width: 10),
              Expanded(
                child: T('Every item is checked against your prescription. Anything a pharmacist can’t approve is refunded straight away.',
                    size: 13, lh: 1.5, color: kSub),
              ),
            ]),
            Card2(
              padding: EdgeInsets.zero,
              child: NRow(
                leading: IconTile('k5152ef', tone: Tone.green),
                title: ref.watch(sampleModeProvider) ? 'SarvaMed Pharmacy, Koramangala' : 'SarvaMed partner pharmacy',
                sub: ref.watch(sampleModeProvider) ? 'Licensed pharmacy · 1.2 km away' : 'A licensed store near your address',
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
          ]),
          t: 4,
        ),
      ],
    );
  }

  Widget _line(_Line l, {required bool first}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: kLine))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: kBlueTint, borderRadius: BorderRadius.circular(14)),
            child: const Center(child: Sv('k461930', size: 26)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(_generics ? l.name.replaceFirst(RegExp(r' \d.*'), ' (generic)') : l.name, size: 15, w: 700),
              T(l.pack, size: 13, color: kSub),
              const SizedBox(height: 8),
              // Price and stepper share a line; with large text the stepper wraps below.
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 6, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  T('₹${_generics ? l.generic : l.price} × ${l.qty}', size: 15, w: 800),
                  if (_generics) ...[
                    const SizedBox(width: 6),
                    Text('₹${l.price}', style: ts(size: 13, color: kMuted).copyWith(decoration: TextDecoration.lineThrough)),
                  ],
                ]),
                _stepper(l),
              ]),
              if (!_generics && l.generic < l.price) ...[
                const SizedBox(height: 6),
                Tap(
                  scale: 0.98,
                  onTap: () => setState(() => _generics = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(color: kGreenTint, borderRadius: BorderRadius.circular(999)),
                    child: T('Generic ₹${l.generic} · save ₹${(l.price - l.generic) * l.qty}', size: 12, w: 800, color: kGreen),
                  ),
                ),
              ],
            ]),
          ),
        ]),
      );

  Widget _stepper(_Line l) {
    Widget btn(IconData icon, VoidCallback? on) => Semantics(
          button: true,
          enabled: on != null,
          label: tr(icon == Icons.add_rounded ? 'Add one' : 'Remove one'),
          excludeSemantics: true,
          child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  on();
                },
          child: MinTap(
            child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: on == null ? kBg : kBlueTint),
            child: Icon(icon, size: 16, color: on == null ? const Color(0xFFB7C3D4) : kSapphire),
          ),
          ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove_rounded, l.qty > 1 ? () => setState(() => l.qty--) : null),
      SizedBox(width: 64, child: T('${l.qty} strips', size: 13, w: 700, color: kSub, align: TextAlign.center)),
      btn(Icons.add_rounded, l.qty < 9 ? () => setState(() => l.qty++) : null),
    ]);
  }

  Widget _bill(String a, String b, {bool green = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(children: [
          Expanded(child: T(a, size: 14, color: kInk2)),
          T(b, size: 14, w: green ? 700 : 400, color: green ? kGreen : kInk2),
        ]),
      );

  Future<void> _pickPayment() async {
    final v = await pickOne(context, 'Pay using', const ['Google Pay', 'PhonePe', 'HDFC Bank card', 'Cash on delivery'], current: _pay);
    if (v != null) {
      payMethod = v;
      setState(() => _pay = v);
    }
  }

  Future<void> _place() async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    try {
      final api = ref.read(apiClientProvider);
      await api.send('DELETE', '/cart');
      for (final l in _lines) {
        await api.send('PUT', '/cart/items/${l.id}', body: {'qty': l.qty});
      }
    } catch (_) {
      // the next screen still shows; the design has no error state here
    }
    if (!mounted) return;
    setState(() => _busy = false);
    go(context, 'RxPaying');
  }
}
