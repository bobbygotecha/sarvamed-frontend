import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/api/api_client.dart';
import '../../core/i18n.dart';
import '../../features/anatomy/anatomy_report.dart';
import 'pdf_kit.dart';
import 'share_files.dart';

/// One body system in a report: its status and what was measured.
class ReportSection {
  const ReportSection(this.name, this.status, this.headline, this.findings, {this.stress, this.organKey, this.organ});
  final String name;

  /// The organ in the 3D model that stands for this system, if any.
  final String? organKey;

  /// A close-up picture of that organ (JPEG).
  final Uint8List? organ;

  ReportSection withOrgan(Uint8List? picture) =>
      ReportSection(name, status, headline, findings, stress: stress, organKey: organKey, organ: picture);

  /// Estimated stress on the organ, as the app shows it: (level 0–3, score).
  final (int, int)? stress;

  /// good | watch | act
  final String status;
  final String headline;
  final List<Finding> findings;
}

/// Everything needed to share a lab report and its analysis.
class ReportShare {
  const ReportShare({
    required this.person,
    this.about,
    required this.title,
    this.lab,
    this.date,
    required this.summary,
    required this.sections,
    this.next = const [],
    this.questions = const [],
    this.recordId,
    this.anatomy,
    this.visuals = const [],
  });

  /// The same report with pictures from the screen added.
  ReportShare withVisuals({Uint8List? anatomy, List<Uint8List> visuals = const [], Map<String, Uint8List> organs = const {}}) =>
      ReportShare(
        person: person,
        about: about,
        title: title,
        lab: lab,
        date: date,
        summary: summary,
        sections: [for (final s in sections) s.withOrgan(organs[s.organKey] ?? s.organ)],
        next: next,
        questions: questions,
        recordId: recordId,
        anatomy: anatomy,
        visuals: visuals,
      );

  /// The 3D body with its labels (JPEG), when it was on screen.
  final Uint8List? anatomy;

  /// Pictures of the screen's cards and charts (PNG).
  final List<Uint8List> visuals;

  final String person;

  /// "62 yrs · Male"
  final String? about;
  final String title;
  final String? lab;
  final String? date;
  final String summary;
  final List<ReportSection> sections;
  final List<(String, String)> next;
  final List<String> questions;

  /// The record holding the original file, when there is one.
  final String? recordId;

  List<Finding> get all => [for (final s in sections) ...s.findings];
  List<Finding> get flagged => all.where((f) => f.flag != 'normal').toList();
}

String _vu(Finding f) => f.unit.isEmpty ? f.value : '${f.value} ${f.unit}';

String _flagWord(String flag) => switch (flag) { 'high' => 'high', 'low' => 'low', 'critical' => 'critical', _ => 'normal' };

/// The message that goes with the files: our summary in a few lines.
String reportShareText(ReportShare r) {
  final b = StringBuffer();
  final meta = [r.lab, r.date].whereType<String>().join(', ');
  b.writeln('${tr(r.person)} · ${tr(r.title)}${meta.isEmpty ? '' : ' (${tr(meta)})'}');
  b.writeln();
  b.writeln(tr('In short: ${tr(r.summary)}'));
  final bad = r.flagged;
  if (bad.isNotEmpty) {
    b.writeln();
    b.writeln(tr('Needs attention:'));
    for (final f in bad) {
      final range = f.range.isEmpty ? '' : tr('; healthy ${f.range}');
      b.writeln('• ${tr(f.name)}: ${_vu(f)} (${tr(_flagWord(f.flag))}$range)');
    }
  }
  final ok = r.all.where((f) => f.flag == 'normal').map((f) => tr(f.name)).toList();
  if (ok.isNotEmpty) {
    b.writeln();
    b.writeln(tr('Normal: ${ok.join(', ')}.'));
  }
  b.writeln();
  b.writeln(tr('Attached: the lab report and SarvaMed’s detailed analysis.'));
  b.write(tr('Shared from SarvaMed. This is not a diagnosis; please discuss it with a doctor.'));
  return b.toString();
}

/// The original report file if the server has one, else a clean copy of the
/// lab's results.
Future<ShareFile> reportFile(ReportShare r, ApiClient api) async {
  final name = fileName('${r.person} ${r.title} report');
  if (r.recordId != null) {
    try {
      final rec = await api.getMap('/records/${r.recordId}');
      final files = rec['files'] as List? ?? const [];
      final url = files.isEmpty ? null : (files.first as Map)['url'] as String?;
      if (url != null && url.startsWith('http')) {
        final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          final pdf = (files.first as Map)['contentType'] == 'application/pdf' || url.toLowerCase().contains('.pdf');
          return ShareFile(pdf ? name : name.replaceAll('.pdf', '.jpg'), res.bodyBytes, mime: pdf ? 'application/pdf' : 'image/jpeg');
        }
      }
    } catch (_) {
      // fall back to the copy below
    }
  }
  return ShareFile(name, await labReportPdf(r));
}

/// A copy of the lab's results, laid out like a lab report.
Future<Uint8List> labReportPdf(ReportShare r) async {
  final b = await PdfBrand.load();
  final doc = pw.Document(theme: b.theme, title: '${r.person} – ${r.title}', author: r.lab ?? 'SarvaMed');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
    header: (_) => pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      margin: const pw.EdgeInsets.only(bottom: 14),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfInk.ink, width: 1.2))),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(r.lab ?? 'Laboratory report', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
            pw.Text('NABL accredited laboratory', style: const pw.TextStyle(fontSize: 8.5, color: PdfInk.sub)),
          ]),
        ),
        pw.Text('LABORATORY REPORT', style: const pw.TextStyle(fontSize: 9, color: PdfInk.sub, letterSpacing: 1.4)),
      ]),
    ),
    footer: (c) => brandFooter(c, 'Results as reported by ${r.lab ?? 'the laboratory'}. Copy prepared by SarvaMed from the lab’s data.'),
    build: (_) => [
      facts([
        ('Patient', r.person),
        if (r.about != null) ('Age / sex', r.about!),
        ('Test', r.title),
        if (r.date != null) ('Sample date', r.date!),
      ]),
      pw.SizedBox(height: 14),
      for (final s in r.sections.where((s) => s.findings.isNotEmpty)) ...[
        h2(s.name),
        pw.Table(
          border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfInk.line, width: 0.6)),
          columnWidths: const {
            0: pw.FlexColumnWidth(3.2),
            1: pw.FlexColumnWidth(1.4),
            2: pw.FlexColumnWidth(1.2),
            3: pw.FlexColumnWidth(2),
            4: pw.FlexColumnWidth(0.8),
          },
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfInk.paper),
              children: [
                for (final h in ['Test', 'Result', 'Unit', 'Reference range', 'Flag'])
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    child: pw.Text(h, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfInk.sub)),
                  ),
              ],
            ),
            for (final f in s.findings)
              pw.TableRow(children: [
                _cell(f.name),
                _cell(f.value, bold: f.flag != 'normal'),
                _cell(f.unit),
                _cell(f.range.replaceAll(' ${f.unit}', '')),
                _cell(switch (f.flag) { 'high' => 'H', 'low' => 'L', 'critical' => 'C', _ => '' }, bold: true, color: PdfInk.red),
              ]),
          ],
        ),
      ],
      pw.SizedBox(height: 18),
      para('H = above the reference range, L = below it, C = critical. Reference ranges come from the laboratory.',
          color: PdfInk.muted, size: 8.5),
    ],
  ));
  return doc.save();
}

pw.Widget _cell(String t, {bool bold = false, PdfColor color = PdfInk.ink}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(t, style: pw.TextStyle(fontSize: 9.5, fontWeight: bold ? pw.FontWeight.bold : null, color: color)),
    );

/// SarvaMed's detailed analysis of the report.
Future<Uint8List> analysisPdf(ReportShare r) async {
  final b = await PdfBrand.load();
  final doc = pw.Document(theme: b.theme, title: 'SarvaMed analysis – ${r.title}', author: 'SarvaMed');
  (PdfColor, PdfColor, String) tone(String status) => switch (status) {
        'good' => (PdfInk.green, PdfInk.greenTint, 'Looks healthy'),
        'act' => (PdfInk.red, PdfInk.redTint, 'Talk to a doctor'),
        _ => (PdfInk.amber, PdfInk.amberTint, 'Keep an eye on'),
      };
  final inShort = pw.Container(
    padding: const pw.EdgeInsets.all(14),
    decoration: pw.BoxDecoration(color: PdfInk.sky, borderRadius: pw.BorderRadius.circular(10)),
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text('IN SHORT', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfInk.sapphire, letterSpacing: 1.2)),
      pw.SizedBox(height: 4),
      para(r.summary, color: PdfInk.ink, size: 11),
    ]),
  );
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
    header: (_) => brandHeader(b, 'Report analysis', right: 'Prepared ${today()}'),
    footer: (c) => brandFooter(c,
        'SarvaMed explains results in plain language to help you talk to your doctor. It is not a diagnosis or a prescription.'),
    build: (_) => [
      pw.Text(r.title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
      pw.SizedBox(height: 2),
      pw.Text([r.person, r.about, r.lab, r.date].whereType<String>().join(' · '), style: const pw.TextStyle(fontSize: 10, color: PdfInk.sub)),
      pw.SizedBox(height: 14),
      if (r.anatomy != null)
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.ClipRRect(
            horizontalRadius: 12,
            verticalRadius: 12,
            child: pw.Image(pw.MemoryImage(r.anatomy!), width: 190),
          ),
          pw.SizedBox(width: 16),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              inShort,
              pw.SizedBox(height: 14),
              pw.Text('AT A GLANCE', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfInk.sub, letterSpacing: 1.2)),
              pw.SizedBox(height: 6),
              for (final s in r.sections)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 7),
                  decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfInk.line, width: 0.6))),
                  child: pw.Row(children: [
                    pw.Expanded(child: pw.Text(s.name, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfInk.ink))),
                    chip(tone(s.status).$3, tone(s.status).$1, tone(s.status).$2),
                  ]),
                ),
              pw.SizedBox(height: 10),
              pw.Row(children: [
                chip('${r.flagged.length} need attention', PdfInk.amber, PdfInk.amberTint),
                pw.SizedBox(width: 6),
                chip('${r.all.length - r.flagged.length} normal', PdfInk.green, PdfInk.greenTint),
              ]),
            ]),
          ),
        ])
      else ...[
        inShort,
        h2('At a glance'),
        pw.Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in r.sections)
            pw.Container(
              width: (PdfPageFormat.a4.width - 72 - 16) / 3,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfInk.line), borderRadius: pw.BorderRadius.circular(8)),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(s.name, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
                pw.SizedBox(height: 4),
                chip(tone(s.status).$3, tone(s.status).$1, tone(s.status).$2),
              ]),
            ),
        ]),
      ],
      for (var i = 0; i < r.sections.length; i++)
        if (r.sections[i].findings.isNotEmpty)
          // The first block carries the heading so it never sits alone.
          i == r.sections.indexWhere((s) => s.findings.isNotEmpty)
              ? pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  h2('Results by body system'),
                  _system(r.sections[i], tone),
                ])
              : _system(r.sections[i], tone),
      if (r.visuals.isNotEmpty)
        pw.Stack(children: [pw.SizedBox(width: double.infinity, child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          h2('Charts'),
          // Same height, lined up on the left.
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (var i = 0; i < r.visuals.length && i < 2; i++) ...[
              if (i > 0) pw.SizedBox(width: 12),
              pw.Image(pw.MemoryImage(r.visuals[i]), height: 175),
            ],
          ]),
          for (final v in r.visuals.skip(2)) pw.Padding(padding: const pw.EdgeInsets.only(top: 12), child: _picture(v)),
        ]))]),
      // Side by side, and kept whole: a Stack never splits across pages.
      if (r.next.isNotEmpty || r.questions.isNotEmpty)
        pw.Stack(children: [
          pw.SizedBox(
            width: double.infinity,
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  h2('What to do next'),
                  bullets([for (final n in r.next) n.$2.isEmpty ? n.$1 : '${n.$1}. ${n.$2}.']),
                ]),
              ),
              pw.SizedBox(width: 20),
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  h2('Questions to ask the doctor'),
                  bullets(r.questions, numbered: true),
                ]),
              ),
            ]),
          ),
        ]),
    ],
  ));
  return doc.save();
}

pw.Widget _system(ReportSection s, (PdfColor, PdfColor, String) Function(String) tone) {
  final t = tone(s.status);
  const stressColors = [PdfInk.green, PdfColor.fromInt(0xFFD9A400), PdfColor.fromInt(0xFFE8622E), PdfInk.line];
  // A Stack never splits across pages, so each body system stays in one piece.
  return pw.Stack(children: [
    pw.SizedBox(width: double.infinity, child: _systemBody(s, t, stressColors)),
  ]);
}

pw.Widget _systemBody(ReportSection s, (PdfColor, PdfColor, String) t, List<PdfColor> stressColors) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 10),
    padding: const pw.EdgeInsets.fromLTRB(14, 12, 14, 6),
    decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfInk.line), borderRadius: pw.BorderRadius.circular(10)),
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        if (s.organ != null) ...[
          pw.ClipRRect(horizontalRadius: 10, verticalRadius: 10, child: pw.Image(pw.MemoryImage(s.organ!), width: 72, height: 72)),
          pw.SizedBox(width: 12),
        ],
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(s.name, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
            if (s.headline.isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 3), child: para(s.headline, color: PdfInk.sub, size: 9.5)),
          ]),
        ),
        chip(t.$3, t.$1, t.$2),
      ]),
      if (s.stress != null)
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 8),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: PdfInk.paper, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Row(children: [
              pw.Expanded(
                  child: pw.Text('ESTIMATED STRESS',
                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfInk.sub, letterSpacing: 1))),
              pw.Text('${const ['None', 'Mild', 'Moderate', 'High'][s.stress!.$1]} · ${s.stress!.$2}/100',
                  style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
            ]),
            pw.SizedBox(height: 6),
            pw.Row(children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) pw.SizedBox(width: 4),
                pw.Expanded(
                  child: pw.Container(
                    height: 5,
                    decoration: pw.BoxDecoration(
                        color: i <= s.stress!.$1 ? stressColors[i] : PdfInk.line, borderRadius: pw.BorderRadius.circular(3)),
                  ),
                ),
              ],
            ]),
            pw.SizedBox(height: 3),
            pw.Row(children: [
              for (final l in ['None', 'Mild', 'Moderate', 'High'])
                pw.Expanded(child: pw.Text(l, style: const pw.TextStyle(fontSize: 7, color: PdfInk.muted))),
            ]),
            pw.SizedBox(height: 4),
            pw.Text('A risk estimate from blood tests, not a scan.', style: const pw.TextStyle(fontSize: 7.5, color: PdfInk.muted)),
          ]),
        ),
      pw.SizedBox(height: 4),
      for (final f in s.findings)
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 6),
          decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfInk.line, width: 0.6))),
          child: pw.Row(children: [
            pw.Expanded(flex: 4, child: pw.Text(f.name, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfInk.ink))),
            pw.Expanded(flex: 3, child: pw.Text(_vu(f), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfInk.ink))),
            pw.Expanded(
                flex: 3, child: pw.Text(f.range.isEmpty ? '' : 'Healthy ${f.range}', style: const pw.TextStyle(fontSize: 8.5, color: PdfInk.sub))),
            pw.SizedBox(
              width: 58,
              child: pw.Align(
                alignment: pw.Alignment.centerRight,
                child: f.flag == 'normal'
                    ? chip('Normal', PdfInk.green, PdfInk.greenTint)
                    : chip(_flagWord(f.flag)[0].toUpperCase() + _flagWord(f.flag).substring(1), PdfInk.amber, PdfInk.amberTint),
              ),
            ),
          ]),
        ),
    ]),
  );
}

// Never taller than a page.
pw.Widget _picture(Uint8List png, {double maxHeight = 640}) => pw.ConstrainedBox(
      constraints: pw.BoxConstraints(maxHeight: maxHeight),
      child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain, alignment: pw.Alignment.topCenter),
    );

/// Builds both files and the message, ready for the share sheet.
Future<(String, List<ShareFile>)> reportBundle(ReportShare r, ApiClient api) async {
  final original = await reportFile(r, api);
  final analysis = ShareFile(fileName('${r.person} ${r.title} SarvaMed analysis'), await analysisPdf(r));
  return (reportShareText(r), [original, analysis]);
}
