import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvamed/dc/dc_node.dart';
import 'package:sarvamed/dc/dc_screen.dart';

/// Writes a PNG of every converted screen to build/shots, with the real
/// fonts, so they can be compared with the design. Runs only when SHOTS=1.
Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  final enabled = Platform.environment['SHOTS'] == '1';
  testWidgets('screen shots', skip: !enabled, (tester) async {
    await _font('PlusJakartaSans', [
      for (final w in [400, 500, 600, 700, 800]) 'assets/fonts/PlusJakartaSans-$w.ttf',
    ]);
    await _font('Caveat', ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf']);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final out = Directory('build/shots')..createSync(recursive: true);
    final files = Directory('assets/screens')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final key = GlobalKey();
    for (final f in files) {
      final name = f.uri.pathSegments.last.replaceAll('.json', '');
      final root = (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)['root'];
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(body: DcScreen(name: name, node: DcNode.fromJson(root))),
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
      if (name == 'Orders') {
        final f = find.textContaining('Medicines for your', findRichText: true);
        for (final e in f.evaluate()) {
          final ro = e.renderObject;
          if (ro is RenderParagraph) {
            final st = ro.text.style ?? (ro.text as TextSpan).children?.first.style;
            // ignore: avoid_print
            print('PROBE size=${ro.size} style=$st');
          }
        }
      }
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${out.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
