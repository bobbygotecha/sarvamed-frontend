import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/i18n.dart';
import 'pdf_kit.dart';
import 'share_files.dart';

class RxMed {
  const RxMed(this.name, this.dose, this.when, this.days);
  final String name;

  /// 1-0-1
  final String dose;
  final String when;
  final int days;

  String get plain {
    final p = dose.split('-');
    const slots = ['morning', 'afternoon', 'night'];
    final times = [
      for (var i = 0; i < p.length && i < 3; i++)
        if (p[i] != '0') '${p[i] == '1' ? '' : '${p[i]} × '}${slots[i]}'
    ];
    return '${times.join(', ')}${when.isEmpty ? '' : ' · $when'} · $days days';
  }
}

class RxShare {
  const RxShare({
    required this.patient,
    this.about,
    required this.doctor,
    this.qualification,
    this.clinic,
    required this.date,
    this.validUntil,
    required this.meds,
    this.advice,
    this.verifiedBy,
  });

  final String patient;
  final String? about;
  final String doctor;
  final String? qualification;
  final String? clinic;
  final String date;
  final String? validUntil;
  final List<RxMed> meds;
  final String? advice;
  final String? verifiedBy;

  static const papa = RxShare(
    patient: 'Rajesh Sharma (Papa)',
    about: '62 yrs · Male',
    doctor: 'Dr. Meera Rao',
    qualification: 'MBBS, MD (General Medicine) · Reg. No. KMC 48213',
    clinic: 'Sunrise Clinic, Indiranagar, Bengaluru',
    date: '18 Nov 2026',
    validUntil: '18 May 2027',
    meds: [
      RxMed('Telmisartan 40 mg tablet', '1-0-0', 'after breakfast', 30),
      RxMed('Metformin 500 mg tablet', '1-0-1', 'after meals', 30),
      RxMed('Atorvastatin 10 mg tablet', '0-0-1', 'at night', 30),
    ],
    advice: 'Review after 1 month. Low salt diet.',
    verifiedBy: 'Priya N., B.Pharm (26 Nov 2026)',
  );
}

String rxShareText(RxShare r) {
  final b = StringBuffer()
    ..writeln(tr('Prescription for ${tr(r.patient)}'))
    ..writeln('${r.doctor}${r.clinic == null ? '' : ', ${r.clinic}'} · ${tr(r.date)}')
    ..writeln()
    ..writeln(tr('Medicines:'));
  for (var i = 0; i < r.meds.length; i++) {
    b.writeln('${i + 1}. ${r.meds[i].name} (${r.meds[i].dose}): ${tr(r.meds[i].plain)}');
  }
  if (r.advice != null) b..writeln()..writeln(tr('Advice: ${tr(r.advice!)}'));
  if (r.validUntil != null) b.writeln(tr('Valid until ${tr(r.validUntil!)}.'));
  b..writeln()..write(tr('Prescription attached. Shared from SarvaMed.'));
  return b.toString();
}

Future<Uint8List> prescriptionPdf(RxShare r) async {
  final b = await PdfBrand.load();
  final doc = pw.Document(theme: b.theme, title: 'Prescription – ${r.patient}', author: r.doctor);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
    header: (_) => brandHeader(b, 'Prescription', right: r.date),
    footer: (c) => brandFooter(
        c, 'Digital copy of the prescription issued by ${r.doctor}. Take medicines only as your doctor advised.'),
    build: (_) => [
      pw.Text(r.doctor, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfInk.ink)),
      if (r.qualification != null) pw.Text(r.qualification!, style: const pw.TextStyle(fontSize: 9.5, color: PdfInk.sub)),
      if (r.clinic != null) pw.Text(r.clinic!, style: const pw.TextStyle(fontSize: 9.5, color: PdfInk.sub)),
      pw.SizedBox(height: 14),
      facts([
        ('Patient', r.patient),
        if (r.about != null) ('Age / sex', r.about!),
        ('Date', r.date),
        if (r.validUntil != null) ('Valid until', r.validUntil!),
      ]),
      h2('Medicines'),
      pw.Table(
        border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: PdfInk.line, width: 0.6)),
        columnWidths: const {
          0: pw.FixedColumnWidth(22),
          1: pw.FlexColumnWidth(3),
          2: pw.FlexColumnWidth(1.1),
          3: pw.FlexColumnWidth(3),
        },
        children: [
          pw.TableRow(decoration: const pw.BoxDecoration(color: PdfInk.paper), children: [
            for (final h in ['#', 'Medicine', 'Dose', 'How to take'])
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: pw.Text(h, style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfInk.sub)),
              ),
          ]),
          for (var i = 0; i < r.meds.length; i++)
            pw.TableRow(children: [
              for (final t in ['${i + 1}', r.meds[i].name, r.meds[i].dose, r.meds[i].plain])
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                  child: pw.Text(t, style: const pw.TextStyle(fontSize: 10, color: PdfInk.ink)),
                ),
            ]),
        ],
      ),
      pw.SizedBox(height: 6),
      para('Dose is morning-afternoon-night. 1-0-1 means one in the morning and one at night.', color: PdfInk.muted, size: 8.5),
      if (r.advice != null) ...[h2('Advice'), para(r.advice!)],
      if (r.verifiedBy != null) ...[h2('Verified'), para('Checked by ${r.verifiedBy}.')],
    ],
  ));
  return doc.save();
}

Future<void> sharePrescription(BuildContext c, RxShare r) async {
  final pdf = await prescriptionPdf(r);
  if (!c.mounted) return;
  await shareWithFiles(c,
      text: rxShareText(r),
      subject: 'Prescription – ${r.patient}',
      files: [ShareFile(fileName('${r.patient} prescription ${r.date}'), pdf)]);
}
