import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Brand colours for printed documents.
abstract final class PdfInk {
  static const ink = PdfColor.fromInt(0xFF10243E);
  static const body = PdfColor.fromInt(0xFF33465F);
  static const sub = PdfColor.fromInt(0xFF5B6B82);
  static const muted = PdfColor.fromInt(0xFF8A99AE);
  static const line = PdfColor.fromInt(0xFFE4EAF2);
  static const paper = PdfColor.fromInt(0xFFF6F8FB);
  static const sapphire = PdfColor.fromInt(0xFF193A65);
  static const navy = PdfColor.fromInt(0xFF10243E);
  static const sky = PdfColor.fromInt(0xFFDCE6F5);
  static const teal = PdfColor.fromInt(0xFF2B7772);
  static const green = PdfColor.fromInt(0xFF1E6B45);
  static const greenTint = PdfColor.fromInt(0xFFE3F1EA);
  static const amber = PdfColor.fromInt(0xFF995800);
  static const amberTint = PdfColor.fromInt(0xFFFDF1E4);
  static const red = PdfColor.fromInt(0xFFBA3D37);
  static const redTint = PdfColor.fromInt(0xFFFBEAE9);
}

/// The fonts and logo, loaded once.
class PdfBrand {
  PdfBrand._(this.theme, this.logo);
  final pw.ThemeData theme;
  final pw.MemoryImage logo;

  static PdfBrand? _cached;

  static Future<PdfBrand> load() async {
    if (_cached != null) return _cached!;
    Future<pw.Font> f(String p) async => pw.Font.ttf(await rootBundle.load(p));
    final theme = pw.ThemeData.withFont(
      base: await f('assets/fonts/PlusJakartaSans-400.ttf'),
      bold: await f('assets/fonts/PlusJakartaSans-800.ttf'),
      fontFallback: [await f('assets/fonts/NotoSansDevanagari-400.ttf')],
    );
    final logo = pw.MemoryImage((await rootBundle.load('assets/brand/app_icon.png')).buffer.asUint8List());
    return _cached = PdfBrand._(theme, logo);
  }
}

/// Header used on SarvaMed's own documents.
pw.Widget brandHeader(PdfBrand b, String kind, {String? right}) => pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 12),
      margin: const pw.EdgeInsets.only(bottom: 16),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 1))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.ClipRRect(horizontalRadius: 6, verticalRadius: 6, child: pw.Image(b.logo, width: 26, height: 26)),
        pw.SizedBox(width: 8),
        pw.Text('SarvaMed', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfInk.sapphire)),
        pw.SizedBox(width: 8),
        pw.Text(kind.toUpperCase(), style: const pw.TextStyle(fontSize: 8, color: PdfInk.muted, letterSpacing: 1.2)),
        pw.Spacer(),
        if (right != null) pw.Text(right, style: const pw.TextStyle(fontSize: 9, color: PdfInk.sub)),
      ]),
    );

/// Footer with page numbers and a note.
pw.Widget brandFooter(pw.Context c, String note) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.line, width: 1))),
      child: pw.Row(children: [
        pw.Expanded(child: pw.Text(note, style: const pw.TextStyle(fontSize: 7.5, color: PdfInk.muted, lineSpacing: 1.5))),
        pw.SizedBox(width: 12),
        pw.Text('Page ${c.pageNumber} of ${c.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfInk.muted)),
      ]),
    );

pw.Widget h2(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Text(t, style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
    );

pw.Widget para(String t, {PdfColor color = PdfInk.body, double size = 10}) =>
    pw.Text(t, style: pw.TextStyle(fontSize: size, color: color, lineSpacing: 3));

pw.Widget chip(String t, PdfColor fg, PdfColor bg) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: pw.BoxDecoration(color: bg, borderRadius: pw.BorderRadius.circular(8)),
      child: pw.Text(t, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: fg)),
    );

pw.Widget bullets(List<String> items, {bool numbered = false}) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (i, t) in items.indexed)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.SizedBox(
                width: 16,
                child: pw.Text(numbered ? '${i + 1}.' : '•', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfInk.sapphire)),
              ),
              pw.Expanded(child: para(t)),
            ]),
          ),
      ],
    );

/// A simple key → value grid (patient, doctor, date…).
pw.Widget facts(List<(String, String)> rows, {int columns = 2}) => pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(color: PdfInk.paper, borderRadius: pw.BorderRadius.circular(8)),
      child: pw.Wrap(spacing: 0, runSpacing: 8, children: [
        for (final r in rows)
          pw.SizedBox(
            width: (PdfPageFormat.a4.width - 72 - 24) / columns,
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text(r.$1.toUpperCase(), style: const pw.TextStyle(fontSize: 7, color: PdfInk.muted, letterSpacing: 0.8)),
              pw.SizedBox(height: 2),
              pw.Text(r.$2, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
            ]),
          ),
      ]),
    );

String today() => DateFormat('d MMM yyyy, h:mm a').format(DateTime.now());
