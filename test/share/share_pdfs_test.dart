import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/native/screens/analysis.dart';
import 'package:sarvamed/native/share/report_share.dart';
import 'package:sarvamed/native/share/rx_share.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('analysis share carries pictures of the screen', (tester) async {
    await _font('PlusJakartaSans', [for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf']);
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AnalysisScreen())));
    await tester.pump(const Duration(seconds: 2));
    final r = await tester.runAsync(() => debugCaptureReport(tester.state(find.byType(AnalysisScreen))));
    expect(r!.visuals, isNotEmpty);
    final dir = Directory('build/shots/pdf')..createSync(recursive: true);
    for (var i = 0; i < r.visuals.length; i++) {
      File('${dir.path}/visual_$i.png').writeAsBytesSync(r.visuals[i]);
    }
    final body = File('test/share/anatomy_sample.jpg').readAsBytesSync();
    final withBody = r.withVisuals(anatomy: body, visuals: r.visuals, organs: {
      for (final s in r.sections)
        if (s.organKey != null && File('test/share/organ_${s.organKey}.jpg').existsSync())
          s.organKey!: File('test/share/organ_${s.organKey}.jpg').readAsBytesSync(),
    });
    final pdf = (await tester.runAsync(() => analysisPdf(withBody)))!;
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    File('${dir.path}/analysis_visual.pdf').writeAsBytesSync(pdf);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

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
