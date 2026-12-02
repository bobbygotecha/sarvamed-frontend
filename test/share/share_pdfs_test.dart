import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/native/screens/analysis.dart';
import 'package:sarvamed/native/share/report_share.dart';
import 'package:sarvamed/native/share/rx_share.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('report share has our summary and builds both PDFs', () async {
    final r = sampleReportShare();
    final text = reportShareText(r);
    expect(text, contains('In short:'));
    expect(text, contains('HbA1c: 7.4 %'));
    expect(text, contains('Attached: the lab report'));
    final lab = await labReportPdf(r);
    final analysis = await analysisPdf(r);
    expect(String.fromCharCodes(lab.take(4)), '%PDF');
    expect(String.fromCharCodes(analysis.take(4)), '%PDF');
    final dir = Directory('build/shots/pdf')..createSync(recursive: true);
    File('${dir.path}/lab_report.pdf').writeAsBytesSync(lab);
    File('${dir.path}/analysis.pdf').writeAsBytesSync(analysis);
    File('${dir.path}/report_text.txt').writeAsStringSync(text);
  });

  test('prescription share lists every medicine', () async {
    final text = rxShareText(RxShare.papa);
    expect(text, contains('Metformin 500 mg tablet (1-0-1): morning, night'));
    final pdf = await prescriptionPdf(RxShare.papa);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    final dir = Directory('build/shots/pdf')..createSync(recursive: true);
    File('${dir.path}/prescription.pdf').writeAsBytesSync(pdf);
    File('${dir.path}/rx_text.txt').writeAsStringSync(text);
  });
}
