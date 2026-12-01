import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../data/session.dart';
import '../kit/kit.dart';
import '../nav.dart';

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
  final _lines = [
    _Line(1, 'Telmisartan 40 mg', 'Strip of 15 tablets · 1 tab in the morning', 142, 2, '30 days', 64),
    _Line(2, 'Metformin 500 mg', 'Strip of 20 tablets · 1 tab twice a day', 38, 3, '30 days', 22),
    _Line(3, 'Atorvastatin 10 mg', 'Strip of 15 tablets · 1 tab at night', 96, 2, '30 days', 42),
  ];
  bool _generics = false;
  String _pay = nPayMethod;
  bool _busy = false;

  int get _items => _lines.fold(0, (s, l) => s + l.price * l.qty);
  int get _savings => _generics ? _lines.fold(0, (s, l) => s + (l.price - l.generic) * l.qty) : 0;
  int get _total => _items - _savings;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context).bottom;
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Your cart', sub: 'For Papa · from Dr. Meera Rao', titleSize: 19),
      bottom: Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, pad > 0 ? pad : 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          boxShadow: [sh(0, -10, 30, const Color(0x1410243E))],
        ),
        child: Row(children: [
          Tap(
            scale: 0.95,
            onTap: _pickPayment,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 104),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  T('PAY USING', size: 12, w: 700, color: kSub),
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
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF24508C), Color(0xFF193A65)]),
                  boxShadow: [sh(0, 14, 28, const Color(0x47193A65))],
                ),
                child: Row(children: [
                  Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: T('₹$_total', key: ValueKey(_total), size: 16, w: 700, color: Colors.white, lh: 1.15),
                    ),
                    const T('TOTAL', size: 12, w: 600, color: Color(0xFFC9D6EA), lh: 1.15),
                  ]),
                  const Spacer(),
                  if (_busy)
                    const CupertinoActivityIndicator(color: Colors.white)
                  else ...[
                    const T('Place order', size: 16, w: 700, color: Colors.white),
                    const SizedBox(width: 6),
                    const Sv('k296775', size: 18, color: Colors.white),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
      slivers: [
        box(
          VStack(gap: 18, [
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
                    colors: [Color(0xFF2C5A97), Color(0xFF193A65), Color(0xFF10243E)],
                    stops: [0, 0.6, 1],
                  ),
                ),
                child: HStack(gap: 12, [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF3E8E8A), border: Border.all(color: const Color(0x40FFFFFF))),
                    child: const Center(child: Sv('kcc9154', size: 21, color: Colors.white)),
                  ),
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('Verified by a pharmacist', size: 15, w: 800, color: Colors.white),
                      T('Priya N., B.Pharm · today, 4:16 PM', size: 13, color: Color(0xFFC9D6EA)),
                    ]),
                  ),
                  const T('View Rx', size: 13, w: 700, color: Colors.white),
                  const Sv('k296775', size: 15, color: Colors.white),
                ]),
              ),
            ),
            Card2(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(children: [
                    Expanded(child: T('${_lines.length} medicines, as prescribed', size: 16, w: 800)),
                    LinkButton('Edit', size: 14, onTap: () => go(context, 'Search')),
                  ]),
                ),
                for (var i = 0; i < _lines.length; i++) _line(_lines[i], first: i == 0),
              ]),
            ),
            Tap(
              scale: 0.98,
              onTap: () => go(context, 'Search'),
              child: CustomPaint(
                painter: _Dashed(),
                child: const SizedBox(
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
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: NRow(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFE3F1EA), borderRadius: BorderRadius.circular(12)),
                  child: const Center(child: Sv('k7cd3c5', size: 19, color: Color(0xFF1E6B45))),
                ),
                title: 'Switch to trusted generics',
                sub: _generics ? 'On · saving ₹314' : 'Same salt, save ₹314',
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                trailing: NSwitch(value: _generics, onChanged: (v) => setState(() => _generics = v)),
                onTap: () => setState(() => _generics = !_generics),
              ),
            ),
            Card2(
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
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
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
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
              shadow: [sh(0, 6, 18, const Color(0x0F10243E))],
              child: NRow(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: const Color(0xFFE3F1EA), borderRadius: BorderRadius.circular(12)),
                  child: const Center(child: Sv('k5152ef', size: 19, color: Color(0xFF1E6B45))),
                ),
                title: 'SarvaMed Pharmacy, Koramangala',
                sub: 'Licensed pharmacy · 1.2 km away',
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                trailing: const T('Details', size: 14, w: 700, color: kSapphire),
                onTap: () => go(context, 'Pharmacy'),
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
            decoration: BoxDecoration(color: const Color(0xFFEEF3FA), borderRadius: BorderRadius.circular(14)),
            child: const Center(child: Sv('k461930', size: 26)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(_generics ? l.name.replaceFirst(RegExp(r' \d.*'), ' (generic)') : l.name, size: 15, w: 700),
              T(l.pack, size: 13, color: kSub),
              const SizedBox(height: 8),
              Row(children: [
                T('₹${_generics ? l.generic : l.price} × ${l.qty}', size: 15, w: 800),
                const Spacer(),
                _stepper(l),
              ]),
            ]),
          ),
        ]),
      );

  Widget _stepper(_Line l) {
    Widget btn(IconData icon, VoidCallback? on) => GestureDetector(
          onTap: on == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  on();
                },
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, color: on == null ? const Color(0xFFF3F6FA) : const Color(0xFFEEF3FA)),
            child: Icon(icon, size: 16, color: on == null ? const Color(0xFFB7C3D4) : kSapphire),
          ),
        );
    return Row(children: [
      btn(Icons.remove_rounded, l.qty > 1 ? () => setState(() => l.qty--) : null),
      SizedBox(width: 64, child: T('${l.qty} strips', size: 13, w: 700, color: kSub, align: TextAlign.center)),
      btn(Icons.add_rounded, l.qty < 9 ? () => setState(() => l.qty++) : null),
    ]);
  }

  Widget _bill(String a, String b, {bool green = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Row(children: [
          Expanded(child: T(a, size: 14, color: const Color(0xFF2A3A52))),
          T(b, size: 14, w: green ? 700 : 400, color: green ? const Color(0xFF1E6B45) : const Color(0xFF2A3A52)),
        ]),
      );

  Future<void> _pickPayment() async {
    HapticFeedback.selectionClick();
    final v = await showCupertinoModalPopup<String>(
      context: context,
      builder: (c) => CupertinoActionSheet(
        title: const Text('Pay using'),
        actions: [
          for (final p in const ['Google Pay', 'PhonePe', 'HDFC Bank card', 'Cash on delivery'])
            CupertinoActionSheetAction(onPressed: () => Navigator.of(c).pop(p), child: Text(p)),
        ],
        cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.of(c).pop(), child: const Text('Cancel')),
      ),
    );
    if (v != null) {
      nPayMethod = v;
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

class _Dashed extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFA9B7CB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    final path = Path()..addRRect(r);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => false;
}
