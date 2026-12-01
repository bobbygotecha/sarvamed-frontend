import 'package:flutter/material.dart';

import '../kit/actions.dart';
import '../kit/kit.dart';
import '../nav.dart';

class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key});

  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  bool _batch = false;

  @override
  Widget build(BuildContext context) {
    final card = [sh(0, 6, 18, const Color(0x0F10243E))];
    Widget item(String name, String price, String qty, String batch, {bool line = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: line ? const Border(top: BorderSide(color: kLine)) : null),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: T(name, size: 14, w: 700)),
              const SizedBox(width: 12),
              T(price, size: 14, w: 700),
            ]),
            const SizedBox(height: 2),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topLeft,
              child: T(_batch ? '$qty · $batch' : qty, size: 12, color: kSub),
            ),
          ]),
        );
    Widget bill(String a, String b, {String? note, Color? color, int w = 400}) => Row(children: [
          T(a, size: 14, color: const Color(0xFF33445C)),
          if (note != null) T(' $note', size: 12, color: kMuted),
          const Spacer(),
          T(b, size: 14, w: w, color: color ?? const Color(0xFF33445C)),
        ]);
    Widget detail(String a, String b, [String? sub]) => Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: kLine))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            T(a, size: 13, color: kSub),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              T(b, size: 13, w: 700),
              if (sub != null) T(sub, size: 11, w: 500, color: kMuted),
            ]),
          ]),
        );
    return NScreen(
      headerHeight: 84,
      header: const TopBar(title: 'Invoice', titleSize: 19, sub: 'INV-2611-48291'),
      bottom: BottomBar(
        child: Row(children: [
          Expanded(
            child: Builder(
              builder: (c) => SecondaryButton('Share', icon: const Sv('k74686c', size: 18, color: kSapphire), onTap: () => shareText(c, 'SarvaMed invoice INV-2611-48291 · ₹590 paid on 26 Nov 2026')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: PrimaryButton('Download PDF', icon: const Sv('k4ba8a1', size: 18, color: Colors.white), onTap: () => toast(context, 'Invoice saved to Files'))),
        ]),
      ),
      slivers: [
        box(
          VStack(gap: 14, [
            Card2(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              shadow: [sh(0, 10, 26, const Color(0x1210243E))],
              child: Column(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE3F1EA)),
                  child: const Center(child: Sv('k8acf4c', size: 22, color: Color(0xFF1E6B45))),
                ),
                const SizedBox(height: 10),
                const T('₹590', size: 34, w: 800, ls: -0.03),
                const T('Paid on 26 Nov 2026 · Google Pay', size: 14, color: kBody),
                const SizedBox(height: 10),
                const Pill('Order #SM-482913 · for Papa', bg: kBg, fg: Color(0xFF33445C), h: 28, padX: 12),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const T('ITEMS', size: 12, w: 800, ls: 0.12, color: kSub),
                  const Spacer(),
                  LinkButton(_batch ? 'Hide batch' : 'Batch and expiry', size: 13, onTap: () => setState(() => _batch = !_batch)),
                ]),
                const SizedBox(height: 4),
                item('Telmisartan 40 mg (Telma 40)', '₹284', '2 × ₹142', 'Batch TL4021 · Exp 08/2028', line: false),
                item('Metformin 500 mg (Glycomet)', '₹114', '3 × ₹38', 'Batch GM1187 · Exp 03/2028'),
                item('Atorvastatin 10 mg (Atorva)', '₹192', '2 × ₹96', 'Batch AV0934 · Exp 11/2027'),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const T('BILL', size: 12, w: 800, ls: 0.12, color: kSub),
                const SizedBox(height: 10),
                bill('Items', '₹526.79'),
                const SizedBox(height: 8),
                bill('GST 12%', '₹63.21', note: '(CGST 6% + SGST 6%)'),
                const SizedBox(height: 8),
                bill('Delivery', 'Free', color: const Color(0xFF1E6B45), w: 700),
                const SizedBox(height: 12),
                CustomPaint(painter: _DashLine(), child: const SizedBox(height: 1, width: double.infinity)),
                const SizedBox(height: 12),
                const Row(children: [T('Total paid', size: 17, w: 800), Spacer(), T('₹590.00', size: 17, w: 800)]),
              ]),
            ),
            Card2(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
              shadow: card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(top: 10, bottom: 4), child: T('DETAILS', size: 12, w: 800, ls: 0.12, color: kSub)),
                detail('Billed to', 'Rajesh Sharma', 'Koramangala, Bengaluru'),
                detail('Prescribed by', 'Dr. Meera Rao', 'KMC 48213'),
                detail('Dispensed by', 'Priya N., B.Pharm', 'KSPC 30418'),
                detail('UPI reference', '433018829104'),
              ]),
            ),
            Tap(
              scale: 0.99,
              onTap: () => go(context, 'Pharmacy'),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Row(children: [
                  Expanded(child: T('Sold by SarvaMed Pharmacy Pvt. Ltd., Koramangala, Bengaluru · DL KA-B21-215554 · GSTIN 29ABCDS1234F1Z5', size: 12, lh: 1.5, color: kSub)),
                  SizedBox(width: 12),
                  Sv('k619d45', size: 16, color: kSub),
                ]),
              ),
            ),
          ]),
          t: 4,
          b: 20,
        ),
      ],
    );
  }
}

class _DashLine extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0xFFC3CEDD)
      ..strokeWidth = 1;
    for (double x = 0; x < s.width; x += 6) {
      canvas.drawLine(Offset(x, 0.5), Offset(x + 3, 0.5), p);
    }
  }

  @override
  bool shouldRepaint(_DashLine old) => false;
}
