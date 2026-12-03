import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/emergency.dart';
import 'pdf_kit.dart';

/// A one-page emergency card to print, keep in a wallet or hand to a
/// hospital.
Future<Uint8List> emergencyPdf(Emergency e) async {
  final b = await PdfBrand.load();
  final doc = pw.Document(theme: b.theme, title: 'Emergency card – ${e.name}', author: 'SarvaMed');
  pw.Widget sec(String title, pw.Widget body) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 10),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.line, width: 0.7))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfInk.sub, letterSpacing: 1)),
          pw.SizedBox(height: 4),
          body,
        ]),
      );
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
    build: (c) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      brandHeader(b, 'Emergency card', right: 'Updated ${today()}'),
      pw.Container(
        padding: const pw.EdgeInsets.all(18),
        decoration: pw.BoxDecoration(color: PdfInk.red, borderRadius: pw.BorderRadius.circular(14)),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('EMERGENCY MEDICAL INFO', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white, letterSpacing: 1.2)),
              pw.SizedBox(height: 4),
              pw.Text(e.name, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
              if (e.about.isNotEmpty) pw.Text(e.about, style: const pw.TextStyle(fontSize: 11, color: PdfColors.white)),
            ]),
          ),
          if (e.blood != null)
            pw.Column(children: [
              pw.Text(e.blood!, style: pw.TextStyle(fontSize: 30, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
              pw.Text('Blood group', style: const pw.TextStyle(fontSize: 9, color: PdfColors.white)),
            ]),
        ]),
      ),
      pw.SizedBox(height: 10),
      sec(
        'ALLERGIES',
        e.allergies.isEmpty
            ? para('None known')
            : pw.Wrap(spacing: 6, runSpacing: 6, children: [for (final a in e.allergies) chip(a, PdfInk.red, PdfInk.redTint)]),
      ),
      if (e.conditions.isNotEmpty) sec('CONDITIONS', para(e.conditions.join(', '), color: PdfInk.ink, size: 11)),
      if (e.medicines.isNotEmpty) sec('CURRENT MEDICINES', bullets(e.medicines)),
      if (e.contacts.isNotEmpty)
        sec(
          'EMERGENCY CONTACTS',
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (final ct in e.contacts)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text('${ct.$1}${ct.$2.isEmpty ? '' : ' (${ct.$2})'}   ${ct.$3}',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
              ),
          ]),
        ),
      if (e.abha != null) sec('ABHA HEALTH ID', para(e.abha!, color: PdfInk.ink, size: 11)),
      sec('IN AN EMERGENCY', para('Call 108 for an ambulance. Show this card to the paramedic or the hospital team.', color: PdfInk.ink, size: 11)),
      pw.Spacer(),
      brandFooter(c, 'Kept up to date in the SarvaMed app. Check details with the family when you can.'),
    ]),
  ));
  return doc.save();
}
