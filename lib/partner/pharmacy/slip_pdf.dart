import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../native/share/pdf_kit.dart';
import 'pharmacy_data.dart';

/// Paper the packing slip prints on: small thermal rolls (58 and 80 mm)
/// and A6 labels.
enum SlipPaper { roll58, roll80, a6 }

extension SlipPaperInfo on SlipPaper {
  String get label => switch (this) { SlipPaper.roll58 => '58 mm', SlipPaper.roll80 => '80 mm', SlipPaper.a6 => 'A6' };

  /// The printable width in mm.
  double get widthMm => switch (this) { SlipPaper.roll58 => 58, SlipPaper.roll80 => 80, SlipPaper.a6 => 105 };

  PdfPageFormat get format => switch (this) {
        // Rolls are as long as the slip.
        SlipPaper.roll58 => const PdfPageFormat(58 * PdfPageFormat.mm, double.infinity, marginAll: 3 * PdfPageFormat.mm),
        SlipPaper.roll80 => const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 4 * PdfPageFormat.mm),
        SlipPaper.a6 => PdfPageFormat.a6.copyWith(
            marginLeft: 8 * PdfPageFormat.mm,
            marginRight: 8 * PdfPageFormat.mm,
            marginTop: 8 * PdfPageFormat.mm,
            marginBottom: 8 * PdfPageFormat.mm),
      };
}

/// "23 Dec 2026, 10:05" in the phone's time.
String slipTime(DateTime? t) {
  if (t == null) return '';
  final l = t.toLocal();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${l.day} ${months[l.month - 1]} ${l.year}, ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// The packing slip as a PDF, in black only (thermal printers), in English
/// like the app's other printed documents.
Future<Uint8List> packingSlipPdf(PackingSlip s, SlipPaper paper, {String store = ''}) async {
  final b = await PdfBrand.load();
  final small = paper == SlipPaper.roll58;
  final base = small ? 7.5 : 9.0;
  final doc = pw.Document(theme: b.theme, title: 'Packing slip ${s.orderNo}', author: store.isEmpty ? 'SarvaMed' : store);
  pw.TextStyle st({double? size, bool bold = false}) =>
      pw.TextStyle(fontSize: size ?? base, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: PdfColors.black);
  pw.Widget rule() => pw.Container(height: 0.8, margin: const pw.EdgeInsets.symmetric(vertical: 5), color: PdfColors.black);
  final cash = s.paymentMethod == 'cash';
  final content = <pw.Widget>[
    pw.Center(child: pw.Text(store.isEmpty ? 'SarvaMed' : store, style: st(size: base + 3, bold: true), textAlign: pw.TextAlign.center)),
    pw.Center(child: pw.Text('PACKING SLIP', style: st(size: base - 1))),
    rule(),
    pw.Row(children: [
      pw.Expanded(child: pw.Text('Order', style: st())),
      pw.Text('#${s.orderNo}', style: st(size: base + 2, bold: true)),
    ]),
    if (s.createdAt != null) pw.Text(slipTime(s.createdAt), style: st(size: base - 1)),
    pw.SizedBox(height: 4),
    pw.Text(s.customerFirstName.isEmpty ? 'Customer' : s.customerFirstName, style: st(size: base + 1, bold: true)),
    pw.Text([s.area, s.pincode].where((x) => x.isNotEmpty).join(' - '), style: st()),
    rule(),
    for (final i in s.items)
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: pw.Text([i.name, if (i.strength.isNotEmpty && !i.name.contains(i.strength)) i.strength].join(' '), style: st())),
          pw.SizedBox(width: 6),
          pw.Text('x ${i.quantity}', style: st(bold: true)),
        ]),
      ),
    rule(),
    if (s.sealCode.isNotEmpty) ...[
      pw.Center(child: pw.Text('SEAL CODE', style: st(size: base - 1))),
      pw.Center(child: pw.Text(s.sealCode, style: st(size: base + 8, bold: true))),
      rule(),
    ],
    pw.Center(
      child: pw.Text(
        cash ? 'CASH: COLLECT Rs ${(s.amountToCollect / 100).toStringAsFixed(2)}' : 'PAID - NOTHING TO COLLECT',
        style: st(size: base + 1.5, bold: true),
        textAlign: pw.TextAlign.center,
      ),
    ),
    pw.SizedBox(height: 6),
    pw.Center(child: pw.Text('Check the seal before handing over.', style: st(size: base - 1.5), textAlign: pw.TextAlign.center)),
  ];
  if (paper == SlipPaper.a6) {
    doc.addPage(pw.MultiPage(pageFormat: paper.format, build: (_) => content));
  } else {
    doc.addPage(pw.Page(pageFormat: paper.format, build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: content)));
  }
  return doc.save();
}
